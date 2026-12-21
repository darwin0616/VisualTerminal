import Foundation

/// 「切換目錄」的目標
public enum DirectoryTarget: Sendable, Equatable {
    case home              // cd 或 cd ~
    case parent            // cd ..
    case root              // cd /
    case previous          // cd -
    case path(String)      // 絕對路徑、相對路徑或 ~/…
}

public enum ShellSessionError: Error, LocalizedError, Sendable, Equatable {
    case changeDirectoryFailed(target: String, message: String)
    case noPreviousDirectory
    case directoryStackEmpty
    case unexpectedOutput(String)
    case invalidAliasName(String)
    case invalidAliasValue

    public var errorDescription: String? {
        switch self {
        case .changeDirectoryFailed(let t, let m): return "無法切換到 \(t)：\(m)"
        case .noPreviousDirectory: return "還沒有上一個位置"
        case .directoryStackEmpty: return "目錄堆疊是空的"
        case .unexpectedOutput(let s): return "伺服器回傳了無法辨識的路徑：\(s)"
        case .invalidAliasName(let n): return "「\(n)」不能當別名的名稱（只能用英文字母、數字和 _ . + -，不能以 - 開頭）"
        case .invalidAliasValue: return "別名的內容不能是空的，也不能有換行"
        }
    }
}

/// 遠端（或本機）的 shell 種類：影響 alias 的寫法
public enum ShellKind: String, Sendable {
    case bash, zsh, other
}

/// 一個別名：`alias name='value'`
public struct ShellAlias: Sendable, Equatable {
    public let name: String
    public let value: String
    public init(name: String, value: String) { self.name = name; self.value = value }
    /// 和 bash 的 `alias` 輸出相同的寫法
    public var definition: String { "alias \(name)=" + ShellQuote.quote(value) }
}

/// 一個 shell 變數（第 14 章）：`name='value'`，匯出的是 `export name='value'`
public struct ShellVariable: Sendable, Equatable {
    public let name: String
    public let value: String
    public let exported: Bool
    public init(name: String, value: String, exported: Bool = false) {
        self.name = name; self.value = value; self.exported = exported
    }
    public var definition: String { (exported ? "export " : "") + name + "=" + ShellQuote.quote(value) }
}

/// 一個「終端機工作階段」：記住目前位置，讓 cd 的效果延續到之後的指令。
///
/// SSH 的每個指令、本機的每次 `zsh -c` 都是全新的 shell，`cd` 執行完就失效。
/// 所以由 app 記住目前位置，每次執行時在前面加上 `cd -- '目前位置' || exit 1;`。
/// - `cd -`（上一個位置）與 pushd / popd 的目錄堆疊也由這裡維護。
/// - 變數由 shell 設定，指令結束時回報結果（見 `runLine` 的 variables），由這裡記住。
/// - alias 與 `set -x` 也一樣會失效，所以也由這裡記住，每次執行時補在指令前面（見 `prefixed`）。
/// - 本身也是 CommandRunner：工作區用它執行指令，就會自動在目前位置執行。
public final class ShellSession: CommandRunner, @unchecked Sendable {
    public let runner: any CommandRunner
    /// 登入時的家目錄（完整路徑，例如 /home/tester）
    public let home: String
    /// 連線時偵測到的 shell
    public let shell: ShellKind

    private let lock = NSLock()
    private var _cwd: String
    private var _previous: String?
    private var _stack: [String] = []   // pushd 推入的位置；最後一個是最上面
    private var _aliases: [ShellAlias] = []
    private var _trace = false
    private var _nounset = false
    private var _noclobber = false
    private var _variables: [ShellVariable] = []
    private var _unset: [String] = []   // 使用者用 unset 移除的變數（登入時就有的，每次都要再移除）

    public var cwd: String { lock.withLock { _cwd } }
    public var previous: String? { lock.withLock { _previous } }
    /// 目錄堆疊（和 bash 的 `dirs` 相同順序：目前位置在最前面）
    public var stack: [String] { lock.withLock { [_cwd] + _stack.reversed() } }
    public var displayName: String { runner.displayName }
    /// 目前的別名（依建立順序）
    public var aliases: [ShellAlias] { lock.withLock { _aliases } }
    /// 這個工作階段設定過的變數（依建立順序）
    public var variables: [ShellVariable] { lock.withLock { _variables } }
    /// `set -x`：執行前先顯示展開後的指令（印在 stderr，每行以 + 開頭）
    public var trace: Bool { lock.withLock { _trace } }
    /// `set -u`：代入不存在的變數時顯示錯誤並停止，不是代入空白
    public var nounset: Bool { lock.withLock { _nounset } }

    /// `set -o noclobber`：`>` 不會覆蓋已經存在的檔案（`>|` 與 `>>` 不受影響）
    public var noclobber: Bool { lock.withLock { _noclobber } }

    /// 連線後建立：先執行一次 pwd 取得家目錄（目前位置從家目錄開始），同時判斷是哪種 shell。
    public static func start(_ runner: any CommandRunner) async throws -> ShellSession {
        let r = try await runner.runCollecting("echo \"${ZSH_VERSION:+zsh}${BASH_VERSION:+bash}\"; pwd")
        let lines = r.stdout.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard r.exitCode == 0, let home = lastLine(r.stdout), home.hasPrefix("/") else {
            throw ShellSessionError.unexpectedOutput(r.stdout + r.stderr)
        }
        return ShellSession(runner: runner, home: home, shell: ShellKind(rawValue: lines.first ?? "") ?? .other)
    }

    init(runner: any CommandRunner, home: String, shell: ShellKind = .bash) {
        self.runner = runner
        self.home = home
        self.shell = shell
        self._cwd = home
    }

    // MARK: 執行指令

    /// 在目前位置執行（目前位置被刪除時，會顯示 cd 的錯誤並以結束碼 1 結束，不會跑到別的目錄去執行）
    public func run(_ command: String) -> AsyncThrowingStream<SSHOutput, Error> {
        runner.run(prefixed(command))
    }

    /// 在終端機裝置裡執行（從目前位置），見 `CommandRunner.runInTerminal`
    public func runInTerminal(_ command: String) -> AsyncThrowingStream<SSHOutput, Error> {
        runner.runInTerminal(prefixed(command))
    }

    /// 執行並保持鍵盤輸入開啟（例如 rm -i 的詢問），從目前位置，見 `CommandRunner.run(_:input:)`
    public func run(_ command: String, input: AsyncStream<String>) -> AsyncThrowingStream<SSHOutput, Error> {
        runner.run(prefixed(command), input: input)
    }

    /// 執行「一行多個指令」（用 ; && || 連接，第 13 章），而且 cd 的效果會留下來：整行交給 shell 執行，
    /// 結束時由 shell 回報最後的目錄，更新目前位置（例如 `cd /etc && ls` 之後在 /etc；`cd etc || cd /etc` 由 shell 決定走哪邊）。
    /// 回報的內容不會出現在輸出裡；中途停止時目前位置不變。
    ///
    /// variables：這一行會設定、匯出或移除的變數名稱（第 14 章）。結束時由 shell 回報它們的值，之後的指令才看得到；
    /// 值由 shell 決定（`MyLANG="$LANG"`、`false && x=1` 都照實際結果）。唯讀的變數（UID…）不會記住。
    ///
    /// sourcing：這一行會 source 一個 script（第 23 章），事先不知道會設定哪些變數。執行前記下所有變數，
    /// 結束時回報新增、改變或移除的變數（只有 bash；shell 內部會自己改變的變數不算）。
    /// 在管線裡 source 時 bash 是在子 shell 執行，目前的 shell 沒有改變，所以也不會記住，和真的 shell 相同。
    public func runLine(_ command: String, input: AsyncStream<String>? = nil, variables names: [String] = [], sourcing: Bool = false) -> AsyncThrowingStream<SSHOutput, Error> {
        let nonce = String(UUID().uuidString.prefix(8))
        let script = prefixedLine(command, nonce: nonce, variables: names, sourcing: sourcing)
        let upstream = input.map { runner.run(script, input: $0) } ?? runner.run(script)
        return AsyncThrowingStream { continuation in
            let task = Task {
                var filter = DirectoryReport(nonce: nonce)
                do {
                    for try await event in upstream {
                        guard case .stdout(let text) = event else { continuation.yield(event); continue }
                        let visible = filter.feed(text)
                        if let (now, before) = filter.directories {
                            self.lock.withLock { self._cwd = now; self._previous = before }
                            self.remember(filter.variables)
                        }
                        if !visible.isEmpty { continuation.yield(.stdout(visible)) }
                    }
                    let rest = filter.finish()
                    if !rest.isEmpty { continuation.yield(.stdout(rest)) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// runLine 實際送出的指令：比 prefixed 多了上一個位置（`cd -` 才有效）與結束時的回報（trap … EXIT，不影響結束碼）。
    /// 回報寫在 { } 裡並把 fd 2、3 導到 /dev/null，set -x 的追蹤才不會顯示這一段。
    func prefixedLine(_ command: String, nonce: String, variables names: [String] = [], sourcing: Bool = false) -> String {
        // 每個變數回報三項：名稱、狀態（v 一般、x 已匯出、u 不存在、o 其他：唯讀、陣列…）、值
        let vars = names.filter(Self.isValidVariableName).map { n in
            let item = { (state: String) in "\\printf '\\037%s\\037%s\\037%s' \(n) \(state) \"${\(n)-}\"" }
            return "case \"$(\\typeset -p \(n) 2>/dev/null)\" in '') \(item("u"));; 'declare -- '*|'typeset \(n)='*|'typeset -g \(n)='*) \(item("v"));; "
                + "'declare -x '*|'export \(n)='*|'typeset -x \(n)='*|'typeset -gx \(n)='*) \(item("x"));; *) \(item("o"));; esac; "
        }.joined()
        let changed = sourcing && shell == .bash ? Self.changedVariablesReport : ""
        let report = "{ \\set +xu; \\printf '\\036\(nonce)\\037%s\\037%s' \"$PWD\" \"$OLDPWD\"; \(vars)\(changed)\\printf '\\036'; } 2>/dev/null 3>/dev/null"
        let trap = "trap " + ShellQuote.quote(report) + " EXIT"
        let snapshot = sourcing && shell == .bash ? [Self.variablesSnapshot] : []
        // 先到上一個位置再到目前位置，cd - 才知道要回哪裡（zsh 不看 OLDPWD 變數，不能直接設定）
        guard let previous else { return prefixed(command, setup: ["unset OLDPWD", trap], snapshot: snapshot) }
        return "cd -- \(ShellQuote.quote(previous)) 2>/dev/null\n" + prefixed(command, setup: [trap], snapshot: snapshot)
    }

    public func close() async { await runner.close() }

    /// 實際送出的指令（顯示給使用者學習時用原本的 command，這個只給執行用）
    ///
    /// 沒有別名、沒有 set -x 時：`cd -- '目前位置' || exit 1; 指令`。
    /// 有的話分成多行（別名要在「下一行」才會生效）：
    /// ```
    /// cd -- '/home/tester' || exit 1
    /// shopt -s expand_aliases          ← 只有 bash：非互動的 bash 預設不展開別名
    /// alias city='echo Antwerp'
    /// set -x                           ← 放在最後，只追蹤使用者的指令
    /// 指令                              ← zsh 是 eval '指令'：zsh -c 會先解析整段，同一段定義的別名不會生效
    /// ```
    public func prefixed(_ command: String) -> String { prefixed(command, setup: []) }

    /// source 之前記下所有變數的名稱與內容（在 App 記住的變數、別名設定好之後，set -x 之前）
    static let variablesSnapshot = "__vt_names=$(compgen -v); __vt_before=$(declare -p)"

    /// shell 內部會自己改變的變數，source 之後不回報
    private static let internalVariables = "__vt_*|BASH*|FUNCNAME|PIPESTATUS|_|RANDOM|SRANDOM|SECONDS|LINENO|EPOCHSECONDS|EPOCHREALTIME|HISTCMD|OLDPWD|PWD|COLUMNS|LINES|OPTIND|OPTERR|GROUPS|DIRSTACK|COMP_WORDBREAKS|SHLVL"

    /// 結束時回報 source 改變的變數：內容和 declare -p 記下的不同的（新增或改變），以及原本有、現在沒有的（移除）
    static let changedVariablesReport =
        "for __vt_n in $(compgen -v); do case $__vt_n in \(internalVariables)) continue;; esac; "
        + "__vt_d=$(declare -p \"$__vt_n\"); case $'\\n'\"$__vt_before\"$'\\n' in *$'\\n'\"$__vt_d\"$'\\n'*) continue;; esac; "
        + "case $__vt_d in 'declare -- '*) __vt_s=v;; 'declare -x '*) __vt_s=x;; *) __vt_s=o;; esac; "
        + "\\printf '\\037%s\\037%s\\037%s' \"$__vt_n\" $__vt_s \"${!__vt_n-}\"; done; "
        + "for __vt_n in $__vt_names; do case $__vt_n in \(internalVariables)) continue;; esac; "
        + "declare -p \"$__vt_n\" >/dev/null 2>&1 || \\printf '\\037%s\\037u\\037' \"$__vt_n\"; done; "

    private func prefixed(_ command: String, setup: [String], snapshot: [String] = [], options: Bool = true) -> String {
        let (cwd, aliases, trace, nounset, noclobber, variables, unset) = lock.withLock { (_cwd, _aliases, _trace && options, _nounset && options, _noclobber && options, _variables, _unset) }
        let cd = "cd -- \(ShellQuote.quote(cwd)) || exit 1"
        // HISTSIZE、HISTFILE… 只有互動的 bash 才有（~/.bashrc 通常會設定）：指令用到時才問一次，結果和真的登入時相同
        let history = shell == .bash && options && (command.contains("HISTSIZE") || command.contains("HISTFILE"))
        guard !aliases.isEmpty || trace || nounset || noclobber || !setup.isEmpty || !variables.isEmpty || !unset.isEmpty || history else { return "\(cd); \(command)" }
        var lines = [cd] + setup
        if history {
            lines.append("eval \"$(bash -ic 'declare -p HISTSIZE HISTFILE HISTFILESIZE' 2>/dev/null </dev/null | grep -E '^declare -[-x] HIST(SIZE|FILE|FILESIZE)=')\"")
        }
        if !variables.isEmpty || !unset.isEmpty {
            // bash 把整段指令放在這個變數，執行 set 時會混進來（包括這些準備的行）
            if shell == .bash { lines.append("unset BASH_EXECUTION_STRING") }
            if !unset.isEmpty { lines.append("unset " + unset.joined(separator: " ")) }
            lines += variables.map(\.definition)
        }
        if !aliases.isEmpty {
            if shell == .bash { lines.append("shopt -s expand_aliases") }
            lines += aliases.map(\.definition)
        }
        lines += snapshot
        if noclobber {
            // zsh 開啟 noclobber 後，>> 也不能建立新檔案；改成和 bash 相同
            if shell == .zsh { lines.append("setopt appendcreate") }
            lines.append("set -o noclobber")
        }
        if nounset { lines.append("set -u") }
        if trace {
            // bash：追蹤改寫到 stdout 的副本（fd 3）。stdout 和 stderr 經 SSH 是兩條管道，順序不保證，
            // 會變成先顯示 Antwerp 才顯示 + echo Antwerp；fd 3 不會被管線改掉，所以 + 行不會流進下一個指令
            if shell == .bash { lines += ["exec 3>&1", "BASH_XTRACEFD=3"] }
            lines.append("set -x")
        }
        lines.append(shell == .zsh && !aliases.isEmpty ? "eval " + ShellQuote.quote(command) : command)
        return lines.joined(separator: "\n")
    }

    // MARK: 萬用字元

    /// 列出這些路徑（可以有萬用字元）在目前位置實際符合的檔案，給「刪除前確認」用：只讀取，不會改動檔案。
    /// 由 shell 自己展開，所以結果和真的執行時相同（包括設定過的變數，例如 LC_ALL）。目錄的最後有 `/`；不存在的不列出。
    public func matches(_ paths: [String]) async throws -> [String] {
        guard !paths.isEmpty else { return [] }
        let words = paths.map(ShellQuote.glob).joined(separator: " ")
        // 檔名可以有換行，所以用 NUL 分隔；zsh 找不到時預設會中斷，改成和 bash 一樣保留原樣
        let script = (shell == .zsh ? "setopt nonomatch; " : "")
            + "for f in \(words); do if [ -d \"$f\" ] && [ ! -L \"$f\" ]; then \\printf '%s/\\0' \"${f%/}\"; "
            + "elif [ -e \"$f\" ] || [ -L \"$f\" ]; then \\printf '%s\\0' \"$f\"; fi; done"
        let r = try await runner.runCollecting(prefixed(script, setup: [], options: false))
        guard r.exitCode == 0 else { throw ShellSessionError.unexpectedOutput(r.stderr.isEmpty ? r.stdout : r.stderr) }
        return r.stdout.split(separator: "\0").map(String.init)
    }

    /// 執行 `find … -print0`，列出找到的檔案，給「對每個檔案執行」之前的確認用（第 20 章）。
    /// find 遇到沒有權限的目錄時結束碼是 1，但找到的檔案仍然正確，所以只有「什麼都沒找到而且有錯誤」才算失敗
    public func found(_ command: String) async throws -> [String] {
        let r = try await runner.runCollecting(prefixed(command, setup: [], options: false))
        if r.exitCode != 0, r.stdout.isEmpty { throw ShellSessionError.unexpectedOutput(r.stderr) }
        return r.stdout.split(separator: "\0").map(String.init)
    }

    // MARK: 變數與提示字元

    private func remember(_ reported: [DirectoryReport.Variable]) {
        lock.withLock {
            for v in reported {
                switch v.state {
                case "v", "x":
                    let new = ShellVariable(name: v.name, value: v.value, exported: v.state == "x")
                    _unset.removeAll { $0 == v.name }
                    if let i = _variables.firstIndex(where: { $0.name == v.name }) { _variables[i] = new } else { _variables.append(new) }
                case "u":
                    _variables.removeAll { $0.name == v.name }
                    if !_unset.contains(v.name) { _unset.append(v.name) }
                default: break
                }
            }
        }
    }

    /// 變數的名稱：英文字母或 _ 開頭，之後可以有數字
    public static func isValidVariableName(_ name: String) -> Bool {
        guard let first = name.unicodeScalars.first, !("0"..."9").contains(first) else { return false }
        return name.unicodeScalars.allSatisfy { $0.isASCII && (CharacterSet.alphanumerics.contains($0) || $0 == "_") }
    }

    /// 設定過 PS1 時：取得提示字元的函式（由 shell 自己展開 \t \u \h \W…）；沒設定過是 nil。
    /// 目前位置與變數在呼叫這個方法時就決定，之後再執行也不會受下一個指令影響。
    public func promptRequest() -> (@Sendable () async -> String?)? {
        guard variables.contains(where: { $0.name == "PS1" }), shell != .other else { return nil }
        let show = shell == .zsh ? "print -rn -- \"${(%)PS1}\"" : "printf %s \"${PS1@P}\""
        let script = prefixed(show, setup: [], options: false)
        return { [runner] in
            guard let r = try? await runner.runCollecting(script), r.exitCode == 0 else { return nil }
            return Self.plainPrompt(r.stdout)
        }
    }

    /// 去掉提示字元裡的顏色與標題控制碼（`\[\033[01;32m\]`），只留文字
    static func plainPrompt(_ s: String) -> String {
        s.replacingOccurrences(of: "\u{1b}\\][^\u{07}]*\u{07}|\u{1b}\\[[0-9;?]*[A-Za-z]|[\u{01}\u{02}]", with: "", options: .regularExpression)
    }

    // MARK: 別名與 set -x

    /// 建立（或取代）別名：先在伺服器上執行 `alias name='value'` 確認可以，成功才記住。回傳執行結果。
    @discardableResult
    public func defineAlias(_ name: String, _ value: String) async throws -> (stdout: String, stderr: String, exitCode: Int32?) {
        guard Self.isValidAliasName(name) else { throw ShellSessionError.invalidAliasName(name) }
        guard !value.trimmingCharacters(in: .whitespaces).isEmpty, !value.contains("\n") else {
            throw ShellSessionError.invalidAliasValue
        }
        let alias = ShellAlias(name: name, value: value)
        let r = try await runner.runCollecting(prefixed(alias.definition))
        if r.exitCode == 0 {
            lock.withLock {
                if let i = _aliases.firstIndex(where: { $0.name == name }) { _aliases[i] = alias } else { _aliases.append(alias) }
            }
        }
        return r
    }

    /// 移除別名：在伺服器上執行 `unalias name`（沒有這個別名時，伺服器會回報 not found、結束碼 1）。成功才忘記。
    @discardableResult
    public func removeAlias(_ name: String) async throws -> (stdout: String, stderr: String, exitCode: Int32?) {
        guard Self.isValidAliasName(name) else { throw ShellSessionError.invalidAliasName(name) }
        let r = try await runner.runCollecting(prefixed("unalias " + name))
        if r.exitCode == 0 { lock.withLock { _aliases.removeAll { $0.name == name } } }
        return r
    }

    /// `set -x`／`set +x`：只改這裡記住的狀態，下一個指令起生效
    public func setTrace(_ on: Bool) {
        lock.withLock { _trace = on }
    }

    /// `set -u`／`set +u`（第 15 章，和 `set -o nounset` 相同）：只改這裡記住的狀態，下一個指令起生效
    public func setNounset(_ on: Bool) {
        lock.withLock { _nounset = on }
    }

    /// `set -o noclobber`／`set +o noclobber`（第 18 章，和 `set -C` 相同）：只改這裡記住的狀態，下一個指令起生效
    public func setNoclobber(_ on: Bool) {
        lock.withLock { _noclobber = on }
    }

    /// 別名的名稱：英文字母、數字、_ . + -，不以 - 開頭（不需要加引號，也不會被當成選項）
    public static func isValidAliasName(_ name: String) -> Bool {
        guard let first = name.unicodeScalars.first, first != "-" else { return false }
        return name.unicodeScalars.allSatisfy { $0.isASCII && (CharacterSet.alphanumerics.contains($0) || "_.+-".unicodeScalars.contains($0)) }
    }

    // MARK: 切換目錄

    /// 切換目錄：真的在伺服器上 cd 一次確認目錄存在，成功才更新目前位置。回傳新的位置。
    @discardableResult
    public func changeDirectory(_ target: DirectoryTarget) async throws -> String {
        let dest: String
        switch target {
        case .home: dest = ShellQuote.quote(home)
        case .parent: dest = ".."
        case .root: dest = "/"
        case .previous:
            guard let p = previous else { throw ShellSessionError.noPreviousDirectory }
            dest = ShellQuote.quote(p)
        case .path(let p): dest = ShellQuote.path(p)
        }
        let new = try await resolve(dest, label: Self.label(of: target))
        lock.withLock {
            _previous = _cwd
            _cwd = new
        }
        return new
    }

    /// pushd：切換到 path，並把原本的位置推入堆疊。回傳堆疊（和 bash 一樣，目前位置在最前面）。
    @discardableResult
    public func pushDirectory(_ path: String) async throws -> [String] {
        let new = try await resolve(ShellQuote.path(path), label: path)
        return lock.withLock {
            _stack.append(_cwd)
            _previous = _cwd
            _cwd = new
            return [_cwd] + _stack.reversed()
        }
    }

    /// popd：回到堆疊最上面的位置（要確認它還存在）。回傳堆疊。
    @discardableResult
    public func popDirectory() async throws -> [String] {
        guard let top = lock.withLock({ _stack.last }) else { throw ShellSessionError.directoryStackEmpty }
        let new = try await resolve(ShellQuote.quote(top), label: top)
        return lock.withLock {
            if !_stack.isEmpty { _stack.removeLast() }
            _previous = _cwd
            _cwd = new
            return [_cwd] + _stack.reversed()
        }
    }

    /// 顯示用：家目錄底下的路徑縮寫成 ~（和 bash 的提示字元相同）
    public func display(_ path: String) -> String {
        if path == home { return "~" }
        if home != "/", path.hasPrefix(home + "/") { return "~" + path.dropFirst(home.count) }
        return path
    }

    public var displayCwd: String { display(cwd) }

    // MARK: 內部

    /// 從目前位置執行 `cd -- 目標 && pwd`，取得切換後的完整路徑
    private func resolve(_ quotedDest: String, label: String) async throws -> String {
        // 不經過 prefixed：切換目錄不需要別名與 set -x（set -x 的追蹤也不該混進來）
        let r = try await runner.runCollecting("cd -- \(ShellQuote.quote(cwd)) || exit 1; cd -- \(quotedDest) && pwd")
        guard r.exitCode == 0 else {
            throw ShellSessionError.changeDirectoryFailed(target: label, message: Self.cleanError(r.stderr))
        }
        guard let path = Self.lastLine(r.stdout), path.hasPrefix("/") else {
            throw ShellSessionError.unexpectedOutput(r.stdout)
        }
        return path
    }

    static func label(of t: DirectoryTarget) -> String {
        switch t {
        case .home: return "~"
        case .parent: return ".."
        case .root: return "/"
        case .previous: return "-"
        case .path(let p): return p
        }
    }

    static func lastLine(_ s: String) -> String? {
        s.split(separator: "\n").last.map(String.init)
    }

    /// 「bash: line 1: cd: /nope: No such file or directory」→「No such file or directory」
    static func cleanError(_ stderr: String) -> String {
        let line = stderr.split(separator: "\n").last.map(String.init) ?? ""
        let parts = line.components(separatedBy: ": ")
        return parts.count > 1 ? parts.last! : (line.isEmpty ? "未知的錯誤" : line)
    }
}
