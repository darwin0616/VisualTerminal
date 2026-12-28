請替 VisualTerminal 第 27 章的拼塊加上欄位與指令。上一步已經在 `BlockKind.swift` 宣告了 `userIdentity`（我的帳號）、`addUser`（新增帳號），在 `BlockOptions.swift` 宣告了 `IdentityTool`（`whoami`、`id`）與 `UsersTool`（`who`、`w`）。**只修改這 2 個檔案**：`Block.swift`、`BlockCommand.swift`，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

核心已經有 `ShellQuote.isValidUserName(_:) -> Bool`（小寫英文字母或 `_` 開頭，之後是小寫英文字母、數字、`_`、`-`，最多 32 個字；符合時不用加引號，也不會是 `-` 開頭）。

## 一、Block.swift
在 `var scriptMode: ScriptMode = .direct …` 的下一行新增：
```swift
var identityTool: IdentityTool = .whoami   // 我的帳號：whoami 或 id
var usersTool: UsersTool = .who            // 登入的使用者：who 或 w
var userName = ""                          // 我的帳號（id）與新增帳號：帳號名稱
```

## 二、BlockCommand.swift
1. 原本的
```swift
        case .onlineUsers:
            return "who"
```
換成
```swift
        case .onlineUsers:
            switch usersTool {
            case .who: return "who"
            case .w: return "w"
            }
```
2. 檔案裡有一段暫時的寫法（`// 【Claude 暫時】第 27 章的新拼塊還沒有指令…` 加上 `default: return nil`），把這 3 行**整段刪掉**，換成下面 2 個 case：
```swift
        case .userIdentity:
            switch identityTool {
            case .whoami:
                return "whoami"
            case .id:
                // 帳號名稱空白：顯示自己；有寫：顯示那個帳號（不存在時 id 會說 no such user）
                let name = userName.trimmingCharacters(in: .whitespaces)
                if name.isEmpty { return "id" }
                guard ShellQuote.isValidUserName(name) else { return nil }
                return "id " + name
            }
        case .addUser:
            let name = userName.trimmingCharacters(in: .whitespaces)
            guard ShellQuote.isValidUserName(name) else { return nil }
            // 一般帳號的 PATH 沒有 /usr/sbin（課本：useradd: command not found），所以寫完整路徑
            return "/usr/sbin/useradd " + name
```

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。

【目前專案的檔案】
```swift
// File: Block.swift
// File: Block.swift
// 一個拼塊：種類與參數；畫面顯示用的指令與目錄操作（組裝 shell 指令在 BlockCommand.swift）
import Foundation
import VisualTerminalCore

struct Block: Identifiable, Equatable, Sendable {
    private(set) var id: UUID
    var kind: BlockKind
    var includeStopped = true
    var columns: [ContainerColumn] = [.name, .status]
    var container = ""
    var path = ""
    var text = ""
    var replacement = ""
    var ignoreCase = true
    var invert = false
    var useRegex = false
    var count = 10
    var reverse = false
    var numeric = false
    var paths: [String] = [""]
    var showAll = false
    var longFormat = false
    var humanSizes = false
    var target: DirectoryTargetKind = .path
    var createParents = false
    var stackAction: StackAction = .push
    var topic = ""
    var manualMode: ManualMode = .full
    var section = 0
    var readMode: ReadMode = .all
    var listSort: ListSort = .name
    var append = false
    var url = ""
    var setTime = false
    var time: Date = Date().addingTimeInterval(-86_400)
    var recursive = false
    var force = false
    var onlyAtEnd = true
    var source = ""                    // 複製位元組的來源（dd 的 if=）；目的地用原本的 path
    var blockSize = 512                // 複製位元組的區塊大小（bs=）；次數用原本的 count
    var byteFormat: ByteFormat = .octal
    var keepOpen = true                // 終端機裝置：顯示之後保持開啟，接收其他分頁送來的文字
    var noNewline = false              // 輸入文字：不換行（echo -n）
    var interpretEscapes = false       // 輸入文字：解讀 \t \n（echo -e）
    var useBinEcho = false             // 輸入文字：用 /bin/echo 程式，不用 shell 內建的 echo
    var interactive = false            // 刪除：逐一詢問（rm -i）
    var commandTypeMode: CommandTypeMode = .type   // 指令類型；指令名稱用原本的 paths
    var aliasMode: AliasMode = .list
    var aliasName = ""
    var aliasValue = ""
    var traceOn = true                 // 顯示展開：true 是 set -x、false 是 set +x
    var seconds = 5                    // 等待（sleep）的秒數
    var expandVariables = false        // 輸入文字、變數的值：代入變數（雙引號，$NAME 換成值）
    var variableMode: VariableMode = .set
    var variableName = ""
    var variableValue = ""
    var exportVariable = false         // 設定變數時同時匯出（export x=…）
    var variableScope: VariableScope = .all
    var nounsetOn = true               // 檢查變數：true 是 set -u、false 是 set +u
    var historyLimited = true          // 歷史紀錄：只列出最近幾個（history 10，數量用原本的 count）；false 是全部
    var repeatMode: RepeatMode = .last
    var repeatNumber = 1
    var repeatText = ""                // 重複執行：開頭或包含的文字
    var expandWildcards = true         // 路徑裡的 * ? [ ] 由 shell 展開；false 時當成一般字元（加引號）
    var expandFiles = false            // 輸入文字：展開檔名（echo *），不加引號
    var errorMode: ErrorMode = .discard   // 錯誤訊息；存到檔案時用原本的 path 與 append
    var includeErrors = false          // 存到檔案：錯誤訊息也存進去（2>&1）
    var forceOverwrite = false         // 存到檔案：強制覆蓋受保護的檔案（>|）
    var noclobberOn = true             // 保護檔案：true 是 set -o noclobber、false 是 set +o noclobber
    var contextMode: ContextMode = .none   // 搜尋：一起顯示前後幾行
    var contextLines = 1
    var replaceAll = true              // 取代：true 換掉每一個，false 只換每一行的第一個
    var countMode: CountMode = .lines
    var sortColumn = 0                 // 排序：從第幾欄開始比較（-k），0 是整行
    var uniqueMode: UniqueMode = .sorted
    var cutByCharacter = false         // 取出欄位：true 依字元位置（-c），false 依分隔字元（-d -f）
    var delimiter = ":"                // 分隔字元；空的是 Tab
    var columnList = "1"               // 例如 1,3 或 2-7
    var translateMode: TranslateMode = .replace   // 轉換字元：用原本的 text 與 replacement
    var compareMode: CompareMode = .onlyInput     // 比較清單：檔案用原本的 path
    var networkTool: NetworkTool = .ifconfig
    var findType: FindType = .any
    var expandPattern = false          // 尋找檔案：名稱（用原本的 text）不加引號，讓 shell 先展開
    var findTimeMode: FindTimeMode = .any
    var useStart = true                // 尋找檔案：比 startTime 新
    var startTime: Date = Date().addingTimeInterval(-7 * 86_400)
    var useEnd = false                 // 尋找檔案：不比 endTime 新
    var endTime: Date = Date()
    var newerFile = ""                 // 尋找檔案：比這個檔案新
    var olderFile = ""                 // 尋找檔案：不比這個檔案新
    var findAction: FindAction = .list // 目的地用原本的 path
    var askEach = false                // 尋找檔案：每個檔案都先詢問（-ok）
    var indexFile = ""                 // 快速尋找、建立索引：自己的索引檔；空的是系統索引
    var compressTool: CompressTool = .gzip
    var keepOriginal = false           // 壓縮、解壓縮：保留原本的檔案（-k）
    var dateMode: DateMode = .full     // 自訂格式用原本的 text
    var unixSeconds = "2000000000"     // 日期時間：要換算的秒數
    var calendarMode: CalendarMode = .current
    var calendarMonth = 1
    var calendarYear = Calendar.current.component(.year, from: Date())
    var regexSyntax: RegexSyntax = .extended   // 搜尋（使用正規表示式時）、取代、修改檔案內容（replaceRegex 時）
    var wholeWord = false              // 搜尋：只找完整的單字（-w）
    var replaceRegex = false           // 取代、修改檔案內容、批次改名：「找」是正規表示式，「換成」可以用 & 與 \1
    var replaceIgnoreCase = false      // 取代、修改檔案內容（I）、批次改名（i）：不分大小寫
    var renameAll = false              // 批次改名：每一個都換（g）
    var renamePreview = false          // 批次改名：只顯示會怎麼改，不改名（-n）
    var substituteOn = false           // 重複執行：取代文字（:s/舊/新）
    var substituteOld = ""
    var substituteNew = ""
    var modeWho: ModeWho = .unspecified        // 變更權限：誰（u g o a；不指定時依 umask）
    var modeOperation: ModeOperation = .add    // 變更權限：加上、拿掉或設成
    var modeRead = false                       // 變更權限：讀取（r）
    var modeWrite = false                      // 變更權限：寫入（w）
    var modeExecute = true                     // 變更權限：執行（x）
    var scriptMode: ScriptMode = .direct       // 執行 script：執行方式

    init(kind: BlockKind) {
        self.id = UUID()
        self.kind = kind
        if kind == .containerLogs {
            self.count = 100
        }
        if kind == .copyBytes {
            self.count = 1
        }
        if kind == .findFiles || kind == .locateFiles {
            self.ignoreCase = false
        }
    }

    /// 內容相同、id 不同的拼塊（把舊指令的拼塊放回拼塊區時用）
    func copied() -> Block {
        var copy = self
        copy.id = UUID()
        return copy
    }

    var cleanedPaths: [String] {
        paths
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /// 「尋找檔案」會對找到的檔案執行動作
    var findChangesFiles: Bool { kind == .findFiles && findAction != .list }

    /// 會改動檔案，畫面上要顯示標籤
    var changesFiles: Bool { kind.writesFile || findChangesFiles }

    /// 會刪除檔案
    var deletesFiles: Bool { kind == .remove || (kind == .findFiles && findAction == .remove) }

    /// 執行時會對每個檔案詢問 y 或 n（find -ok）
    var asksEachFile: Bool { findChangesFiles && askEach }

    /// 這種拼塊的路徑可以用萬用字元
    var usesWildcards: Bool {
        switch kind {
        case .readFile where readMode == .redirect: return false
        case .readFile, .listDirectory, .fileType, .copy, .move, .remove, .rename, .byteDump, .findFiles, .compress, .decompress, .editFile, .changeMode, .runScript: return true
        default: return false
        }
    }

    /// 路徑裡有沒有萬用字元（不管要不要展開）
    var hasWildcardPath: Bool {
        usesWildcards && cleanedPaths.contains { ShellQuote.hasWildcard($0) }
    }

    var heredocTrailer: String? {
        guard kind == .text, !expandVariables, !expandFiles else { return nil }
        let trimmed = text.trimmingCharacters(in: .newlines)
        guard !trimmed.isEmpty, trimmed.contains("\n") else { return nil }
        return ShellQuote.heredoc(trimmed).trailer
    }

    var directoryAction: DirectoryAction? {
        switch kind {
        case .changeDirectory:
            switch target {
            case .home: return .cd(.home)
            case .parent: return .cd(.parent)
            case .root: return .cd(.root)
            case .previous: return .cd(.previous)
            case .path:
                let p = path.trimmingCharacters(in: .whitespaces)
                return p.isEmpty ? nil : .cd(.path(p))
            }
        case .directoryStack:
            switch stackAction {
            case .push:
                let p = path.trimmingCharacters(in: .whitespaces)
                return p.isEmpty ? nil : .pushd(p)
            case .pop:
                return .popd
            }
        case .alias:
            let name = aliasName.trimmingCharacters(in: .whitespaces)
            switch aliasMode {
            case .define:
                guard ShellSession.isValidAliasName(name),
                      !aliasValue.trimmingCharacters(in: .whitespaces).isEmpty,
                      !aliasValue.contains("\n") else { return nil }
                return .alias(name, aliasValue)
            case .remove:
                guard ShellSession.isValidAliasName(name) else { return nil }
                return .unalias(name)
            case .list, .query, .run:
                return nil
            }
        case .traceExpansion:
            return .trace(traceOn)
        case .unboundCheck:
            return .nounset(nounsetOn)
        case .overwriteGuard:
            return .noclobber(noclobberOn)
        case .historyList:
            if !historyLimited { return .history(nil) }
            return count < 1 ? nil : .history(count)
        case .historyRepeat:
            let base: HistoryEvent
            switch repeatMode {
            case .last:
                base = .last
            case .number:
                guard repeatNumber >= 1 else { return nil }
                base = .number(repeatNumber)
            case .prefix, .containing:
                let t = repeatText.trimmingCharacters(in: .whitespaces)
                if t.isEmpty || t.contains("\n") { return nil }
                base = repeatMode == .prefix ? .prefix(t) : .containing(t)
            }
            if !substituteOn { return .again(base) }
            guard HistoryEvent.isValidSubstitution(substituteOld, substituteNew) else { return nil }
            return .again(.substitute(base, substituteOld, substituteNew))
        default:
            return nil
        }
    }

    var displayCommand: String? {
        switch kind {
        case .changeDirectory:
            switch target {
            case .home: return "cd"
            case .parent: return "cd .."
            case .root: return "cd /"
            case .previous: return "cd -"
            case .path:
                let p = path.trimmingCharacters(in: .whitespaces)
                return p.isEmpty ? nil : "cd " + ShellQuote.path(p)
            }
        case .directoryStack:
            switch stackAction {
            case .push:
                let p = path.trimmingCharacters(in: .whitespaces)
                return p.isEmpty ? nil : "pushd " + ShellQuote.path(p)
            case .pop:
                return "popd"
            }
        case .alias:
            switch directoryAction {
            case .alias(let name, let value): return ShellAlias(name: name, value: value).definition
            case .unalias(let name): return "unalias " + name
            default: return command
            }
        case .traceExpansion:
            return traceOn ? "set -x" : "set +x"
        case .unboundCheck:
            return nounsetOn ? "set -u" : "set +u"
        case .overwriteGuard:
            return noclobberOn ? "set -o noclobber" : "set +o noclobber"
        case .historyList, .historyRepeat:
            switch directoryAction {
            case .history(nil): return "history"
            case .history(let n?): return "history " + String(n)
            case .again(let event): return event.description
            default: return nil
            }
        default:
            return command
        }
    }
}
```

```swift
// File: BlockCommand.swift
// File: BlockCommand.swift
// 每種拼塊組出的 shell 指令（逐字規定，見 steps/ 的規格與 vt-*-blocks 驗收）
import Foundation
import VisualTerminalCore

extension Block {
    var command: String? { command(embedding: nil) }

    /// 一個路徑參數：要展開萬用字元時用 glob，否則全部加引號
    private func pathArgument(_ p: String) -> String {
        expandWildcards ? ShellQuote.glob(p) : ShellQuote.path(p)
    }

    /// argument 是內嵌的參數，例如 `$(which passwd)`：照原樣接在指令最後（不加引號）；nil 是沒有內嵌
    func command(embedding argument: String?) -> String? {
        if argument != nil, !kind.acceptsEmbedded { return nil }
        let embedded = argument.map { " " + $0 } ?? ""
        switch kind {
        case .containerList:
            guard !columns.isEmpty else { return nil }
            let ordered = ContainerColumn.allCases.filter { columns.contains($0) }
            let format = ordered.map(\.template).joined(separator: "\\t")
            var cmd = "docker ps"
            if includeStopped { cmd += " -a" }
            cmd += " --format " + ShellQuote.quote(format)
            return cmd
        case .containerLogs:
            let c = container.trimmingCharacters(in: .whitespaces)
            guard !c.isEmpty, count >= 1 else { return nil }
            return "docker logs --tail \(count) " + ShellQuote.quote(c) + " 2>&1"
        case .readFile:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty || argument != nil else { return nil }
            if readMode == .redirect {
                // < 只能接一個檔案，而且不展開萬用字元
                guard cleaned.count == 1, argument == nil else { return nil }
                return "cat < " + ShellQuote.path(cleaned[0])
            }
            var cmd: String
            switch readMode {
            case .all: cmd = "cat"
            case .reverse: cmd = "tac"
            case .head:
                guard count >= 1 else { return nil }
                cmd = "head -n \(count)"
            case .tail:
                guard count >= 1 else { return nil }
                cmd = "tail -n \(count)"
            case .follow: cmd = "tail -f"
            case .strings: cmd = "strings"
            case .pager: cmd = "more"
            case .gzip: cmd = "zcat"
            case .bzip2: cmd = "bzcat"
            case .redirect: return nil
            }
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            if !cleaned.isEmpty {
                cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            }
            return cmd + embedded
        case .search:
            guard !text.isEmpty else { return nil }
            var cmd = "grep"
            if ignoreCase { cmd += " -i" }
            if invert { cmd += " -v" }
            if wholeWord { cmd += " -w" }
            if useRegex {
                switch regexSyntax {
                case .basic: cmd += " -G"
                case .extended: cmd += " -E"
                case .perl: cmd += " -P"
                }
            } else {
                cmd += " -F"
            }
            if contextMode != .none {
                guard contextLines >= 1 else { return nil }
                switch contextMode {
                case .after: cmd += " -A\(contextLines)"
                case .before: cmd += " -B\(contextLines)"
                case .both: cmd += " -C\(contextLines)"
                default: break
                }
            }
            cmd += " -- " + ShellQuote.quote(text)
            return cmd
        case .replace:
            guard let args = sedArguments else { return nil }
            return "sed " + args
        case .head:
            guard count >= 1 else { return nil }
            return "head -n \(count)"
        case .tail:
            guard count >= 1 else { return nil }
            return "tail -n \(count)"
        case .countLines:
            switch countMode {
            case .lines: return "wc -l"
            case .words: return "wc -w"
            case .bytes: return "wc -c"
            case .all: return "wc"
            }
        case .sort:
            var cmd = "sort"
            if reverse { cmd += " -r" }
            if numeric { cmd += " -n" }
            if sortColumn >= 1 { cmd += " -k\(sortColumn)" }
            return cmd
        case .unique:
            switch uniqueMode {
            case .sorted: return "sort -u"
            case .adjacent: return "uniq"
            case .counted: return "uniq -c"
            }
        case .currentDirectory:
            return "pwd"
        case .listDirectory:
            var opts = ""
            if showAll { opts += "a" }
            if longFormat { opts += "l" }
            if humanSizes { opts += "h" }
            if reverse { opts += "r" }
            if listSort == .size { opts += "S" }
            if listSort == .time { opts += "t" }
            let cleaned = cleanedPaths
            var cmd = "ls"
            if !opts.isEmpty { cmd += " -" + opts }
            if !cleaned.isEmpty {
                if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
                cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            }
            return cmd + embedded
        case .changeDirectory, .directoryStack:
            return nil
        case .makeDirectory:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            var cmd = "mkdir"
            if createParents { cmd += " -p" }
            if p.hasPrefix("-") { cmd += " --" }
            cmd += " " + ShellQuote.path(p)
            return cmd
        case .removeDirectory:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            var cmd = "rmdir"
            if createParents { cmd += " -p" }
            if p.hasPrefix("-") { cmd += " --" }
            cmd += " " + ShellQuote.path(p)
            return cmd
        case .manual:
            let t = topic.trimmingCharacters(in: .whitespaces)
            guard !t.isEmpty else { return nil }
            switch manualMode {
            case .full:
                var cmd = "MANPAGER=cat MANWIDTH=80 man"
                if (1...9).contains(section) { cmd += " \(section)" }
                cmd += " " + ShellQuote.quote(t) + " | col -bx"
                return cmd
            case .summary:
                return "whatis " + ShellQuote.quote(t)
            case .keyword:
                return "man -k " + ShellQuote.quote(t)
            case .location:
                return "whereis -m " + ShellQuote.quote(t)
            }
        case .text:
            let trimmed = text.trimmingCharacters(in: .newlines)
            guard !trimmed.isEmpty || argument != nil else { return nil }
            if expandVariables || expandFiles || !trimmed.contains("\n") {
                var cmd = useBinEcho ? "/bin/echo" : "echo"
                if noNewline { cmd += " -n" }
                if interpretEscapes { cmd += " -e" }
                if trimmed.isEmpty {
                    return cmd + embedded
                }
                let quoted = expandFiles ? ShellQuote.globWords(trimmed) : (expandVariables ? ShellQuote.expanding(trimmed) : ShellQuote.quote(trimmed))
                return cmd + " " + quoted + embedded
            }
            if argument != nil { return nil }
            return "cat " + ShellQuote.heredoc(trimmed).redirect
        case .saveToFile:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            let symbol = append ? ">> " : (forceOverwrite ? ">| " : "> ")
            var result = symbol + ShellQuote.path(p)
            if includeErrors { result += " 2>&1" }
            return result
        case .fileType:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty || argument != nil else { return nil }
            var cmd = "file"
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            if !cleaned.isEmpty {
                cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            }
            return cmd + embedded
        case .download:
            let u = url.trimmingCharacters(in: .whitespaces)
            guard u.hasPrefix("http://") || u.hasPrefix("https://") || u.hasPrefix("ftp://") else { return nil }
            return "wget " + ShellQuote.quote(u)
        case .touchFile:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty else { return nil }
            var cmd = "touch"
            if setTime {
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "en_US_POSIX")
                formatter.dateFormat = "yyyyMMddHHmm"
                cmd += " -t " + formatter.string(from: time)
            }
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            cmd += " " + cleaned.map { ShellQuote.path($0) }.joined(separator: " ")
            return cmd
        case .copy:
            let cleaned = cleanedPaths
            let dest = path.trimmingCharacters(in: .whitespaces)
            guard !cleaned.isEmpty, !dest.isEmpty else { return nil }
            var cmd = "cp"
            if recursive { cmd += " -r" }
            if cleaned.contains(where: { $0.hasPrefix("-") }) || dest.hasPrefix("-") { cmd += " --" }
            cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            cmd += " " + ShellQuote.path(dest)
            return cmd
        case .move:
            let cleaned = cleanedPaths
            let dest = path.trimmingCharacters(in: .whitespaces)
            guard !cleaned.isEmpty, !dest.isEmpty else { return nil }
            var cmd = "mv"
            if cleaned.contains(where: { $0.hasPrefix("-") }) || dest.hasPrefix("-") { cmd += " --" }
            cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            cmd += " " + ShellQuote.path(dest)
            return cmd
        case .remove:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty else { return nil }
            var cmd = "rm"
            if interactive { cmd += recursive ? " -ri" : " -i" }
            else if recursive && force { cmd += " -rf" }
            else if recursive { cmd += " -r" }
            else if force { cmd += " -f" }
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            return cmd
        case .rename:
            guard !text.isEmpty else { return nil }
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty else { return nil }
            let flags = (renameAll ? "g" : "") + (replaceIgnoreCase ? "i" : "")
            let expr: String
            if replaceRegex {
                guard let e = RegexScript.substitution(text, replacement, flags: flags) else { return nil }
                expr = e
            } else {
                var find = ""
                for ch in text {
                    if "\\\\/.*+?()[]{}^$|".contains(ch) {
                        find.append("\\")
                    }
                    find.append(ch)
                }
                if onlyAtEnd { find += "$" }
                var repl = ""
                for ch in replacement {
                    if "\\\\/$@&".contains(ch) {
                        repl.append("\\")
                    }
                    repl.append(ch)
                }
                expr = "s/" + find + "/" + repl + "/" + flags
            }
            var cmd = "rename" + (renamePreview ? " -n" : "") + " " + ShellQuote.quote(expr)
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            return cmd
        case .copyBytes:
            let src = source.trimmingCharacters(in: .whitespaces)
            let dst = path.trimmingCharacters(in: .whitespaces)
            guard !src.isEmpty, !dst.isEmpty, count >= 1, blockSize >= 1 else { return nil }
            guard !dst.hasPrefix("/dev/") else { return nil }
            return "dd " + ShellQuote.operand("if", src) + " " + ShellQuote.operand("of", dst) + " count=\(count) bs=\(blockSize)"
        case .byteDump:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty else { return nil }
            var cmd = "od"
            switch byteFormat {
            case .character: cmd += " -c"
            case .hex: cmd += " -t x1"
            case .octal: break
            }
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            return cmd
        case .terminalDevice:
            var cmd = "tty; who am i"
            if keepOpen { cmd += "; sleep infinity" }
            return cmd
        case .splitArguments:
            let raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !raw.isEmpty else { return nil }
            for bad in ["`", "$(", ";", "|", "&", "<", ">", "\n"] where raw.contains(bad) { return nil }
            return "printf '[%s]\\n' " + raw
        case .commandType:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty, !cleaned.contains(where: { $0.hasPrefix("-") }) else { return nil }
            let names = cleaned.map { ShellQuote.quote($0) }.joined(separator: " ")
            switch commandTypeMode {
            case .type: return "type " + names
            case .all: return "type -a " + names
            case .which: return "which " + names
            }
        case .alias:
            let name = aliasName.trimmingCharacters(in: .whitespaces)
            switch aliasMode {
            case .list:
                return "alias"
            case .query:
                guard ShellSession.isValidAliasName(name) else { return nil }
                return "alias " + name
            case .run:
                guard ShellSession.isValidAliasName(name) else { return nil }
                return name
            case .define, .remove:
                return nil
            }
        case .traceExpansion:
            return nil
        case .wait:
            guard seconds >= 1 else { return nil }
            return "sleep " + String(seconds)
        case .thenAlways, .thenSuccess, .thenFailure, .background:
            return nil
        case .variable:
            let name = variableName.trimmingCharacters(in: .whitespaces)
            guard ShellSession.isValidVariableName(name) else { return nil }
            switch variableMode {
            case .set:
                guard !variableValue.contains("\n") else { return nil }
                let value = expandVariables ? ShellQuote.expanding(variableValue) : ShellQuote.quote(variableValue)
                return (exportVariable ? "export " : "") + name + "=" + value
            case .export:
                return "export " + name
            case .unset:
                return "unset " + name
            }
        case .listVariables:
            switch variableScope {
            case .all: return "set"
            case .exported: return "env"
            }
        case .childShell:
            return "bash"
        case .embed, .unboundCheck, .historyList, .historyRepeat, .overwriteGuard:
            return nil
        case .errorOutput:
            switch errorMode {
            case .discard: return "2> /dev/null"
            case .merge: return "2>&1"
            case .file:
                let p = path.trimmingCharacters(in: .whitespaces)
                guard !p.isEmpty else { return nil }
                return (append ? "2>> " : "2> ") + ShellQuote.path(p)
            }
        case .cutColumns:
            let list = columnList.trimmingCharacters(in: .whitespaces)
            guard ShellQuote.isColumnList(list) else { return nil }
            if cutByCharacter {
                return "cut -c" + list
            }
            if delimiter.isEmpty {
                return "cut -f" + list
            }
            if delimiter.count == 1 && delimiter.first!.isASCII && delimiter != "\n" {
                return "cut -d" + ShellQuote.quote(delimiter) + " -f" + list
            }
            return nil
        case .translate:
            guard !text.isEmpty else { return nil }
            let from = (text.hasPrefix("-") ? "-- " : "") + ShellQuote.quote(text)
            switch translateMode {
            case .replace:
                guard !replacement.isEmpty else { return nil }
                return "tr " + from + " " + ShellQuote.quote(replacement)
            case .delete:
                return "tr -d " + from
            case .keep:
                return "tr -cd " + from
            case .squeeze:
                return "tr -s " + from
            }
        case .compareLines:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            let options: String
            switch compareMode {
            case .all: options = ""
            case .common: options = " -12"
            case .onlyInput: options = " -23"
            case .onlyFile: options = " -13"
            }
            let separator = p.hasPrefix("-") ? " -- - " : " - "
            return "comm" + options + separator + ShellQuote.path(p)
        case .tee:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            return "tee" + (append ? " -a" : "") + (p.hasPrefix("-") ? " --" : "") + " " + ShellQuote.path(p)
        case .onlineUsers:
            return "who"
        case .networkInfo:
            switch networkTool {
            case .ifconfig: return "/sbin/ifconfig"
            case .ip: return "ip addr"
            }
        case .findFiles:
            guard let base = findBase else { return nil }
            if findAction == .list { return base }
            let verb = askEach ? " -ok " : " -exec "
            if findAction == .remove {
                return base + verb + "rm {} \\;"
            }
            if findAction == .copy || findAction == .move {
                let dest = path.trimmingCharacters(in: .whitespaces)
                guard !dest.isEmpty else { return nil }
                var d = dest
                if d.hasPrefix("-") { d = "./" + d }
                if !d.contains("{}") && !d.hasSuffix("/") { d += "/" }
                let cmdName = findAction == .copy ? "cp" : "mv"
                return base + verb + cmdName + " {} " + ShellQuote.placeholder(d) + " \\;"
            }
            return nil
        case .locateFiles:
            let t = text.trimmingCharacters(in: .whitespaces)
            guard !t.isEmpty else { return nil }
            var cmd = "locate"
            if ignoreCase { cmd += " -i" }
            let idx = indexFile.trimmingCharacters(in: .whitespaces)
            if !idx.isEmpty { cmd += " -d " + ShellQuote.path(idx) }
            cmd += " -- " + ShellQuote.quote(t)
            return cmd
        case .updateIndex:
            let idx = indexFile.trimmingCharacters(in: .whitespaces)
            if idx.isEmpty { return "updatedb" }
            let src = source.trimmingCharacters(in: .whitespaces)
            let start = src.isEmpty ? "~" : src
            return "updatedb -l 0 -o " + ShellQuote.path(idx) + " -U " + ShellQuote.path(start)
        case .compress, .decompress:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty else { return nil }
            let isCompress = kind == .compress
            let toolName: String
            if isCompress {
                toolName = compressTool == .gzip ? "gzip" : "bzip2"
            } else {
                toolName = compressTool == .gzip ? "gunzip" : "bunzip2"
            }
            var cmd = toolName
            if keepOriginal { cmd += " -k" }
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            return cmd
        case .showDate:
            switch dateMode {
            case .full: return "date"
            case .ymd: return "date +%Y/%m/%d"
            case .seconds: return "date +%s"
            case .custom:
                guard !text.isEmpty, !text.contains("\n") else { return nil }
                return "date " + ShellQuote.quote("+" + text)
            case .convert:
                let s = unixSeconds.trimmingCharacters(in: .whitespaces)
                guard let n = Int(s) else { return nil }
                return "date -d @" + String(n)
            }
        case .calendar:
            switch calendarMode {
            case .current: return "cal"
            case .year:
                guard (1...9999).contains(calendarYear) else { return nil }
                return "cal " + String(calendarYear)
            case .month:
                guard (1...9999).contains(calendarYear), (1...12).contains(calendarMonth) else { return nil }
                return "cal " + String(calendarMonth) + " " + String(calendarYear)
            }
        case .editFile:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty, let args = sedArguments else { return nil }
            var cmd = "sed -i " + args
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            return cmd
        case .changeMode:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty else { return nil }
            let permissions = (modeRead ? "r" : "") + (modeWrite ? "w" : "") + (modeExecute ? "x" : "")
            // 加上、拿掉至少要選一種；設成（=）可以都不選（拿掉全部）
            guard !permissions.isEmpty || modeOperation == .assign else { return nil }
            var cmd = "chmod " + modeWho.letter + modeOperation.symbol + permissions
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            return cmd
        case .runScript:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty, !p.contains("\n") else { return nil }
            // 直接執行與 . 要有路徑（沒有 / 時加上 ./，課本的寫法）；- 開頭的檔名也加上 ./，才不會被當成選項
            let local = p.contains("/") ? p : "./" + p
            let safe = p.hasPrefix("-") ? "./" + p : p
            let base: String
            switch scriptMode {
            case .direct: base = ShellQuote.path(local)
            case .bash: base = "bash " + ShellQuote.path(safe)
            case .trace: base = "bash -x " + ShellQuote.path(safe)
            case .source: base = "source " + ShellQuote.path(safe)
            case .dot: base = ". " + ShellQuote.path(local)
            }
            // 參數（$1、$2…）：和檔案拼塊一樣可以用萬用字元；- 開頭的照原樣傳（script 自己處理選項，例如 getopts）
            let arguments = cleanedPaths.map { pathArgument($0) }
            return arguments.isEmpty ? base : base + " " + arguments.joined(separator: " ")
        // 【Claude 暫時】第 27 章的新拼塊還沒有指令（下一步會換掉）
        default:
            return nil
        }
    }

    /// sed 後面的參數，給「取代」與「修改檔案內容」共用
    var sedArguments: String? {
        guard !text.isEmpty else { return nil }
        let flags = (replaceAll ? "g" : "") + (replaceIgnoreCase ? "I" : "")
        if replaceRegex {
            if regexSyntax == .perl { return nil }
            guard let script = RegexScript.substitution(text, replacement, flags: flags) else { return nil }
            return (regexSyntax == .extended ? "-E " : "") + ShellQuote.quote(script)
        }
        return ShellQuote.quote("s/" + escapeFind(text) + "/" + escapeReplacement(replacement) + "/" + flags)
    }

    /// find 的起點與條件，不包含動作；沒填完是 nil
    private var findBase: String? {
        let starts = cleanedPaths.isEmpty ? ["."] : cleanedPaths
        let startPart = starts.map { p -> String in
            let q = p.hasPrefix("-") ? "./" + p : p
            return pathArgument(q)
        }.joined(separator: " ")
        var cmd = "find " + startPart
        switch findType {
        case .file: cmd += " -type f"
        case .directory: cmd += " -type d"
        case .link: cmd += " -type l"
        case .any: break
        }
        let name = text.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty {
            cmd += (ignoreCase ? " -iname " : " -name ") + (expandPattern ? ShellQuote.glob(name) : ShellQuote.quote(name))
        }
        switch findTimeMode {
        case .any: break
        case .dates:
            guard useStart || useEnd else { return nil }
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd HH:mm"
            if useStart { cmd += " -newermt " + ShellQuote.quote(formatter.string(from: startTime)) }
            if useEnd { cmd += " ! -newermt " + ShellQuote.quote(formatter.string(from: endTime)) }
        case .files:
            let newer = newerFile.trimmingCharacters(in: .whitespaces)
            let older = olderFile.trimmingCharacters(in: .whitespaces)
            guard !newer.isEmpty || !older.isEmpty else { return nil }
            if !newer.isEmpty { cmd += " -newer " + ShellQuote.path(newer) }
            if !older.isEmpty { cmd += " ! -newer " + ShellQuote.path(older) }
        }
        return cmd
    }

    /// 先列出「尋找檔案」會改動哪些檔案（不執行動作）；其他情況是 nil
    var findListCommand: String? {
        // 【Claude 修正】15b 漏掉「沒填完（例如沒有目的地）時是 nil」
        guard findChangesFiles, command != nil, let base = findBase else { return nil }
        return base + " -print0"
    }
}
```

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。