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
    var identityTool: IdentityTool = .whoami   // 我的帳號：whoami 或 id
    var usersTool: UsersTool = .who            // 登入的使用者：who 或 w
    var userName = ""                          // 我的帳號（id）與新增帳號：帳號名稱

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
