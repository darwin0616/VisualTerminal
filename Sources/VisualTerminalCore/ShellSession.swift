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

    public var errorDescription: String? {
        switch self {
        case .changeDirectoryFailed(let t, let m): return "無法切換到 \(t)：\(m)"
        case .noPreviousDirectory: return "還沒有上一個位置"
        case .directoryStackEmpty: return "目錄堆疊是空的"
        case .unexpectedOutput(let s): return "伺服器回傳了無法辨識的路徑：\(s)"
        }
    }
}

/// 一個「終端機工作階段」：記住目前位置，讓 cd 的效果延續到之後的指令。
///
/// SSH 的每個指令、本機的每次 `zsh -c` 都是全新的 shell，`cd` 執行完就失效。
/// 所以由 app 記住目前位置，每次執行時在前面加上 `cd -- '目前位置' || exit 1;`。
/// - `cd -`（上一個位置）與 pushd / popd 的目錄堆疊也由這裡維護。
/// - 本身也是 CommandRunner：工作區用它執行指令，就會自動在目前位置執行。
public final class ShellSession: CommandRunner, @unchecked Sendable {
    public let runner: any CommandRunner
    /// 登入時的家目錄（完整路徑，例如 /home/tester）
    public let home: String

    private let lock = NSLock()
    private var _cwd: String
    private var _previous: String?
    private var _stack: [String] = []   // pushd 推入的位置；最後一個是最上面

    public var cwd: String { lock.withLock { _cwd } }
    public var previous: String? { lock.withLock { _previous } }
    /// 目錄堆疊（和 bash 的 `dirs` 相同順序：目前位置在最前面）
    public var stack: [String] { lock.withLock { [_cwd] + _stack.reversed() } }
    public var displayName: String { runner.displayName }

    /// 連線後建立：先執行一次 pwd 取得家目錄，目前位置從家目錄開始。
    public static func start(_ runner: any CommandRunner) async throws -> ShellSession {
        let r = try await runner.runCollecting("pwd")
        guard r.exitCode == 0, let home = lastLine(r.stdout), home.hasPrefix("/") else {
            throw ShellSessionError.unexpectedOutput(r.stdout + r.stderr)
        }
        return ShellSession(runner: runner, home: home)
    }

    init(runner: any CommandRunner, home: String) {
        self.runner = runner
        self.home = home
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

    public func close() async { await runner.close() }

    /// 實際送出的指令（顯示給使用者學習時用原本的 command，這個只給執行用）
    public func prefixed(_ command: String) -> String {
        "cd -- \(ShellQuote.quote(cwd)) || exit 1; \(command)"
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
        let r = try await runner.runCollecting("\(prefixed("")) cd -- \(quotedDest) && pwd")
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
