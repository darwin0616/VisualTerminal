請替 VisualTerminal 新增 2 種拼塊的**宣告**（第 27 章 introduction to users 用），並替「登入的使用者」加上一個選項。這一步**只修改這 2 個檔案**：`BlockKind.swift`、`BlockOptions.swift`。指令、畫面之後的步驟再做（其他檔案的 `switch` 已經有暫時的 `default`）。其他檔案都不要動，也不要輸出。

原本的程式碼（8 個分類、63 種拼塊、所有屬性、所有選項、所有註解）一律**保持原樣**，只做下面寫到的修改。

## 一、BlockKind.swift
1. 新增 2 個 case（加在 `case changeMode, runScript` 的下一行）：
```swift
case userIdentity, addUser
```

| case | category | isSource | isWrite | title | symbol | summary |
|---|---|---|---|---|---|---|
| `userIdentity` | `.source` | true | false | 我的帳號 | `person.crop.circle` | 顯示自己的帳號名稱（whoami），或帳號的編號與群組（id） |
| `addUser` | `.source` | true | **true** | 新增帳號（useradd） | `person.badge.plus` | 在伺服器上新增一個帳號（需要 root 權限，一般帳號會失敗） |

   - `category`、`title`、`symbol`、`summary` 這 4 個 `switch` 各加上 2 個新的 case。
   - `isSource` 的清單（`.editFile, .changeMode, .runScript` 那一行）最後加上 `.userIdentity, .addUser`。
   - `isWrite` 的清單（`.editFile, .changeMode` 那一行）最後加上 `.addUser`。
   - 其他屬性（`isNavigation`、`isTerminal`、`isSession`、`isAlone`、`isConnector`、`acceptsEmbedded`）不用改。

2. 原本的 `onlineUsers` 要多一個 `w` 選項，所以改 2 個文字（其他不變）：
   - title：`登入的使用者（who）` 改成 `登入的使用者`
   - summary：改成 `列出目前登入這台伺服器的使用者（who），或加上他們正在執行的指令（w）`

## 二、BlockOptions.swift
在檔案最後新增 2 個 enum，寫法和檔案裡的 `ScriptMode` 相同（`String, CaseIterable, Identifiable, Sendable`，有 `id` 與 `title`）：

| enum | case 與 title（依順序） |
|---|---|
| `IdentityTool` | `whoami` 帳號名稱（whoami）；`id` 編號與群組（id） |
| `UsersTool` | `who` 登入的使用者（who）；`w` 加上正在執行的指令（w） |

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。

【目前專案的檔案】
```swift
// File: BlockKind.swift
// File: BlockKind.swift
// 拼塊的分類與種類（名稱、圖示、說明、性質）
import Foundation
import VisualTerminalCore

enum BlockCategory: String, CaseIterable, Identifiable, Sendable {
    case source, filter, output, file, directory, help, shell, control

    var id: String { rawValue }

    var title: String {
        switch self {
        case .source: return "資料來源"
        case .filter: return "過濾與處理"
        case .output: return "輸出"
        case .file: return "檔案"
        case .directory: return "目錄"
        case .help: return "說明"
        case .shell: return "Shell 設定"
        case .control: return "控制運算子"
        }
    }
}

enum BlockKind: String, CaseIterable, Identifiable, Sendable {
    case containerList, containerLogs, readFile
    case search, replace, head, tail, countLines, sort, unique
    case currentDirectory, listDirectory, changeDirectory, directoryStack, makeDirectory, removeDirectory
    case manual
    case text, saveToFile, fileType, download, touchFile, copy, move, remove, rename
    case copyBytes, byteDump, terminalDevice
    case splitArguments, commandType, alias, traceExpansion
    case thenAlways, thenSuccess, thenFailure, background, wait
    case variable, listVariables, childShell
    case embed, unboundCheck
    case historyList, historyRepeat
    case errorOutput, overwriteGuard
    case cutColumns, translate, compareLines, tee, onlineUsers, networkInfo
    case findFiles, locateFiles, updateIndex, compress, decompress, showDate, calendar
    case editFile
    case changeMode, runScript

    var id: String { rawValue }

    var category: BlockCategory {
        switch self {
        case .containerList, .containerLogs, .readFile, .text: return .source
        case .search, .replace, .head, .tail, .countLines, .sort, .unique: return .filter
        case .saveToFile: return .output
        case .fileType, .download, .touchFile, .copy, .move, .remove, .rename, .copyBytes, .byteDump: return .file
        case .currentDirectory, .listDirectory, .changeDirectory, .directoryStack, .makeDirectory, .removeDirectory: return .directory
        case .manual, .splitArguments, .commandType: return .help
        case .alias, .traceExpansion, .variable, .listVariables, .childShell, .unboundCheck, .historyList, .historyRepeat: return .shell
        case .terminalDevice: return .source
        case .thenAlways, .thenSuccess, .thenFailure, .background, .wait, .embed: return .control
        case .errorOutput: return .output
        case .overwriteGuard: return .shell
        case .cutColumns, .translate, .compareLines, .tee: return .filter
        case .onlineUsers, .networkInfo: return .source
        case .findFiles, .locateFiles, .updateIndex, .compress, .decompress: return .file
        case .showDate, .calendar: return .source
        case .editFile: return .file
        case .changeMode: return .file
        case .runScript: return .shell
        }
    }

    var isSource: Bool {
        switch self {
        case .containerList, .containerLogs, .readFile, .text,
             .currentDirectory, .listDirectory, .makeDirectory, .removeDirectory, .manual,
             .fileType, .download, .touchFile, .copy, .move, .remove, .rename,
             .copyBytes, .byteDump, .terminalDevice,
             .splitArguments, .commandType, .alias,
             .variable, .listVariables, .childShell,
             .onlineUsers, .networkInfo,
             .findFiles, .locateFiles, .updateIndex, .compress, .decompress, .showDate, .calendar,
             .editFile, .changeMode, .runScript:
            return true
        case .wait: return true
        default: return false
        }
    }

    var isNavigation: Bool {
        switch self {
        case .changeDirectory, .directoryStack: return true
        default: return false
        }
    }

    var isWrite: Bool {
        switch self {
        case .makeDirectory, .removeDirectory, .saveToFile, .download, .touchFile, .copy, .move, .remove, .rename, .copyBytes,
             .updateIndex, .compress, .decompress, .editFile, .changeMode: return true
        default: return false
        }
    }

    /// 會寫入檔案，畫面上要顯示「寫入」。tee 是過濾拼塊，所以不能放在 isWrite（isWrite 的拼塊只能單獨一段）
    var writesFile: Bool {
        isWrite || self == .tee
    }

    var isSink: Bool {
        self == .saveToFile
    }

    /// 要用終端機裝置（pty）執行，而且只能單獨使用
    var isTerminal: Bool {
        self == .terminalDevice
    }

    /// 改變工作階段的設定（別名、set -x、變數）或啟動子 shell，一段裡只能單獨使用
    var isSession: Bool {
        self == .alias || self == .traceExpansion || self == .variable || self == .childShell || self == .unboundCheck || self == .historyList || self == .historyRepeat || self == .overwriteGuard
    }

    /// 整個拼塊區只能有這一塊：不能用連接拼塊接其他指令，也不能在背景執行
    var isAlone: Bool {
        switch self {
        case .terminalDevice, .traceExpansion, .unboundCheck, .directoryStack, .historyList, .historyRepeat, .overwriteGuard: return true
        default: return false
        }
    }

    /// 連接拼塊：把前後兩段指令寫在同一行
    var isConnector: Bool {
        connectorSymbol != nil
    }

    /// 連接拼塊在指令裡的寫法
    var connectorSymbol: String? {
        switch self {
        case .thenAlways: return ";"
        case .thenSuccess: return "&&"
        case .thenFailure: return "||"
        case .embed: return "$( )"
        default: return nil
        }
    }

    /// 可以接在「內嵌 $( )」後面，把內嵌的結果當成參數
    var acceptsEmbedded: Bool {
        switch self {
        case .text, .listDirectory, .readFile, .fileType: return true
        default: return false
        }
    }

    /// 後面可以接「錯誤訊息」。刪除不行（rm -i 的詢問也是錯誤輸出，會看不到）；說明文件不行（指令裡有管線，只會作用在 col）
    var acceptsErrorOutput: Bool {
        if isSession || isTerminal || self == .remove || self == .manual { return false }
        return isSource || category == .filter
    }

    var title: String {
        switch self {
        case .containerList: return "容器清單"
        case .containerLogs: return "容器日誌"
        case .readFile: return "讀取檔案"
        case .search: return "搜尋"
        case .replace: return "取代"
        case .head: return "前幾行"
        case .tail: return "後幾行"
        case .countLines: return "計算行數"
        case .sort: return "排序"
        case .unique: return "去除重複"
        case .currentDirectory: return "目前位置"
        case .listDirectory: return "列出目錄"
        case .changeDirectory: return "切換目錄"
        case .directoryStack: return "目錄堆疊"
        case .makeDirectory: return "建立目錄"
        case .removeDirectory: return "刪除空目錄"
        case .manual: return "說明文件"
        case .text: return "輸入文字"
        case .saveToFile: return "存到檔案"
        case .fileType: return "檔案類型"
        case .download: return "下載"
        case .touchFile: return "建立空檔／更新時間"
        case .copy: return "複製"
        case .move: return "搬移／改名"
        case .remove: return "刪除"
        case .rename: return "批次改名"
        case .copyBytes: return "複製位元組（dd）"
        case .byteDump: return "位元組內容（od）"
        case .terminalDevice: return "終端機裝置"
        case .splitArguments: return "拆解參數"
        case .commandType: return "指令類型"
        case .alias: return "別名"
        case .traceExpansion: return "顯示展開"
        case .thenAlways: return "然後（;）"
        case .thenSuccess: return "成功才（&&）"
        case .thenFailure: return "失敗才（||）"
        case .background: return "背景執行（&）"
        case .wait: return "等待（sleep）"
        case .variable: return "變數"
        case .listVariables: return "變數清單"
        case .childShell: return "子 shell（bash）"
        case .embed: return "內嵌 $( )"
        case .unboundCheck: return "檢查變數"
        case .historyList: return "歷史紀錄"
        case .historyRepeat: return "重複執行"
        case .errorOutput: return "錯誤訊息"
        case .overwriteGuard: return "保護檔案"
        case .cutColumns: return "取出欄位（cut）"
        case .translate: return "轉換字元（tr）"
        case .compareLines: return "比較清單（comm）"
        case .tee: return "同時存檔（tee）"
        case .onlineUsers: return "登入的使用者（who）"
        case .networkInfo: return "網路設定"
        case .findFiles: return "尋找檔案（find）"
        case .locateFiles: return "快速尋找（locate）"
        case .updateIndex: return "建立索引（updatedb）"
        case .compress: return "壓縮"
        case .decompress: return "解壓縮"
        case .showDate: return "日期時間（date）"
        case .calendar: return "月曆（cal）"
        case .editFile: return "修改檔案內容（sed -i）"
        case .changeMode: return "變更權限（chmod）"
        case .runScript: return "執行 script"
        }
    }

    var symbol: String {
        switch self {
        case .containerList: return "shippingbox"
        case .containerLogs: return "doc.text"
        case .readFile: return "folder"
        case .search: return "magnifyingglass"
        case .replace: return "text.badge.checkmark"
        case .head: return "arrow.up.to.line"
        case .tail: return "arrow.down.to.line"
        case .countLines: return "number"
        case .sort: return "arrow.up.arrow.down"
        case .unique: return "line.3.horizontal.decrease"
        case .currentDirectory: return "location"
        case .listDirectory: return "list.bullet"
        case .changeDirectory: return "arrow.right.circle"
        case .directoryStack: return "square.stack"
        case .makeDirectory: return "folder.badge.plus"
        case .removeDirectory: return "folder.badge.minus"
        case .manual: return "book"
        case .text: return "character.cursor.ibeam"
        case .saveToFile: return "square.and.arrow.down"
        case .fileType: return "doc.questionmark"
        case .download: return "arrow.down.circle"
        case .touchFile: return "doc.badge.plus"
        case .copy: return "doc.on.doc"
        case .move: return "arrow.right.doc.on.clipboard"
        case .remove: return "trash"
        case .rename: return "pencil.and.list.clipboard"
        case .copyBytes: return "square.stack.3d.down.right"
        case .byteDump: return "number.square"
        case .terminalDevice: return "apple.terminal"
        case .splitArguments: return "text.word.spacing"
        case .commandType: return "questionmark.square"
        case .alias: return "tag"
        case .traceExpansion: return "eye"
        case .thenAlways: return "arrow.right"
        case .thenSuccess: return "checkmark.circle"
        case .thenFailure: return "xmark.circle"
        case .background: return "moon"
        case .wait: return "hourglass"
        case .variable: return "dollarsign.circle"
        case .listVariables: return "list.bullet.rectangle"
        case .childShell: return "macwindow.on.rectangle"
        case .embed: return "curlybraces"
        case .unboundCheck: return "exclamationmark.questionmark"
        case .historyList: return "clock.arrow.circlepath"
        case .historyRepeat: return "repeat"
        case .errorOutput: return "exclamationmark.bubble"
        case .overwriteGuard: return "lock.doc"
        case .cutColumns: return "rectangle.split.3x1"
        case .translate: return "character.textbox"
        case .compareLines: return "arrow.left.arrow.right.square"
        case .tee: return "arrow.triangle.branch"
        case .onlineUsers: return "person.2"
        case .networkInfo: return "network"
        case .findFiles: return "doc.text.magnifyingglass"
        case .locateFiles: return "hare"
        case .updateIndex: return "books.vertical"
        case .compress: return "archivebox"
        case .decompress: return "shippingbox"
        case .showDate: return "clock"
        case .calendar: return "calendar"
        case .editFile: return "pencil.and.list.clipboard"
        case .changeMode: return "lock.open"
        case .runScript: return "scroll"
        }
    }

    var summary: String {
        switch self {
        case .containerList: return "列出伺服器上的 docker 容器"
        case .containerLogs: return "讀取指定容器的日誌"
        case .readFile: return "讀取伺服器上的檔案內容"
        case .search: return "篩選含有（或不含）指定文字的行"
        case .replace: return "把文字取代成另一段文字"
        case .head: return "只保留前幾行"
        case .tail: return "只保留後幾行"
        case .countLines: return "計算輸出的行數"
        case .sort: return "依字母或數字排序"
        case .unique: return "去除重複的行"
        case .currentDirectory: return "顯示目前所在的目錄"
        case .listDirectory: return "列出目錄中的檔案與資料夾"
        case .changeDirectory: return "切換到指定目錄"
        case .directoryStack: return "推入或取出目錄堆疊"
        case .makeDirectory: return "建立新的目錄"
        case .removeDirectory: return "刪除空的目錄"
        case .manual: return "查詢指令或檔案的說明"
        case .text: return "自己輸入一行或多行文字"
        case .saveToFile: return "把前面的結果存成檔案（覆蓋或附加）"
        case .fileType: return "判斷檔案的真正類型（不看副檔名）"
        case .download: return "從網址下載檔案到目前位置"
        case .touchFile: return "建立空檔案，或修改檔案的時間"
        case .copy: return "複製檔案或目錄"
        case .move: return "搬移或改名檔案"
        case .remove: return "刪除檔案或目錄（無法復原）"
        case .rename: return "把多個檔名中的文字換掉"
        case .copyBytes: return "從來源複製固定大小的資料到檔案"
        case .byteDump: return "逐位元組顯示檔案內容（八進位、字元或十六進位）"
        case .terminalDevice: return "顯示這個分頁的終端機裝置（tty、who am i），可以接收其他分頁送來的文字"
        case .splitArguments: return "看 shell 把一行參數拆成幾個（引號、空白、反斜線的效果）"
        case .commandType: return "查詢指令是內建、別名還是程式，以及放在哪裡（type、which）"
        case .alias: return "列出、查詢、建立、移除或執行指令的別名（alias）"
        case .traceExpansion: return "執行前先顯示 shell 展開後的指令（set -x）"
        case .thenAlways: return "前一段結束後，不管成功或失敗都執行下一段"
        case .thenSuccess: return "前一段成功（結束碼 0）才執行下一段"
        case .thenFailure: return "前一段失敗（結束碼不是 0）才執行下一段"
        case .background: return "放在最後：不等這一行結束，可以馬上執行別的指令"
        case .wait: return "暫停指定的秒數"
        case .variable: return "設定、匯出或移除 shell 變數（x=42、export、unset）"
        case .listVariables: return "列出全部的變數（set）或已匯出的變數（env）"
        case .childShell: return "啟動另一個 shell，在輸入欄打指令，看得到哪些變數"
        case .embed: return "左邊整段先在子 shell 執行，結果當成右邊指令的參數"
        case .unboundCheck: return "使用不存在的變數時顯示錯誤（set -u）"
        case .historyList: return "列出這個分頁執行過的指令（history）"
        case .historyRepeat: return "再執行一次舊的指令（!!、!編號、!開頭、搜尋）"
        case .errorOutput: return "前一個指令的錯誤訊息要丟掉、存檔或併入輸出（2>）"
        case .overwriteGuard: return "存檔時不覆蓋已經存在的檔案（set -o noclobber）"
        case .cutColumns: return "每一行只留下指定的欄位或字元"
        case .translate: return "把字元換成別的、刪除，或把連續重複的變成一個"
        case .compareLines: return "和另一個檔案比較，找出相同或不同的行（兩邊都要先排序）"
        case .tee: return "把中間的結果存到檔案，同時繼續往下傳"
        case .onlineUsers: return "列出目前登入這台伺服器的使用者"
        case .networkInfo: return "顯示網路介面與 IP 位址（ifconfig、ip）"
        case .findFiles: return "依名稱、類型、時間找檔案，可以對每個檔案執行動作"
        case .locateFiles: return "用索引找檔案，很快，但找不到剛建立的檔案"
        case .updateIndex: return "建立或更新「快速尋找」用的索引"
        case .compress: return "壓縮檔案（gzip、bzip2）"
        case .decompress: return "還原壓縮過的檔案（gunzip、bunzip2）"
        case .showDate: return "顯示伺服器的日期與時間，可以指定格式"
        case .calendar: return "顯示某個月或某一年的月曆"
        case .editFile: return "直接在檔案裡取代文字，不用另外存檔"
        case .changeMode: return "讓檔案可以執行（+x），或改變誰可以讀寫"
        case .runScript: return "執行寫好的 script，或用 source 讓它改變目前的 shell"
        }
    }
}
```

```swift
// File: BlockOptions.swift
// File: BlockOptions.swift
// 拼塊參數用的選項（容器欄位、目錄目標、讀取方式、排序…）與目錄操作
import Foundation
import VisualTerminalCore

enum ContainerColumn: String, CaseIterable, Identifiable, Sendable {
    case name, image, status, ports

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name: return "名稱"
        case .image: return "映像"
        case .status: return "狀態"
        case .ports: return "Port"
        }
    }

    var template: String {
        switch self {
        case .name: return "{{.Names}}"
        case .image: return "{{.Image}}"
        case .status: return "{{.Status}}"
        case .ports: return "{{.Ports}}"
        }
    }
}

enum DirectoryTargetKind: String, CaseIterable, Identifiable, Sendable {
    case home, parent, root, previous, path

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "家目錄"
        case .parent: return "上一層"
        case .root: return "根目錄"
        case .previous: return "上一個位置"
        case .path: return "指定路徑"
        }
    }
}

enum StackAction: String, CaseIterable, Identifiable, Sendable {
    case push, pop

    var id: String { rawValue }

    var title: String {
        switch self {
        case .push: return "推入並切換（pushd）"
        case .pop: return "取出並返回（popd）"
        }
    }
}

enum ManualMode: String, CaseIterable, Identifiable, Sendable {
    case full, summary, keyword, location

    var id: String { rawValue }

    var title: String {
        switch self {
        case .full: return "完整說明（man）"
        case .summary: return "一行簡介（whatis）"
        case .keyword: return "關鍵字搜尋（man -k）"
        case .location: return "檔案位置（whereis）"
        }
    }
}

enum ReadMode: String, CaseIterable, Identifiable, Sendable {
    case all, reverse, head, tail, follow, strings, pager, redirect, gzip, bzip2

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部內容（cat）"
        case .reverse: return "倒過來（tac）"
        case .head: return "前幾行（head）"
        case .tail: return "後幾行（tail）"
        case .follow: return "持續追蹤（tail -f）"
        case .strings: return "可讀字串（strings）"
        case .pager: return "分頁（more）"
        case .redirect: return "從檔案輸入（cat <）"
        case .gzip: return "gzip 壓縮檔（zcat）"
        case .bzip2: return "bzip2 壓縮檔（bzcat）"
        }
    }
}

enum ListSort: String, CaseIterable, Identifiable, Sendable {
    case name, size, time

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name: return "名稱"
        case .size: return "大小"
        case .time: return "修改時間"
        }
    }
}

/// 由工作階段（ShellSession）處理、不是直接執行 shell 指令的操作：目錄、別名、set -x
enum DirectoryAction: Equatable, Sendable {
    case cd(DirectoryTarget)
    case pushd(String)
    case popd
    case alias(String, String)   // 建立別名：名稱、內容
    case unalias(String)         // 移除別名
    case trace(Bool)             // true：set -x；false：set +x
    case nounset(Bool)           // true：set -u；false：set +u
    case history(Int?)           // history（nil：全部）或 history 5
    case again(HistoryEvent)     // 重複執行：!!、!55、!e、!?42
    case noclobber(Bool)         // true：set -o noclobber；false：set +o noclobber
}

enum ByteFormat: String, CaseIterable, Identifiable, Sendable {
    case octal, character, hex

    var id: String { rawValue }

    var title: String {
        switch self {
        case .octal: return "八進位"
        case .character: return "字元（-c）"
        case .hex: return "十六進位（-t x1）"
        }
    }
}

enum CommandTypeMode: String, CaseIterable, Identifiable, Sendable {
    case type, all, which

    var id: String { rawValue }

    var title: String {
        switch self {
        case .type: return "類型（type）"
        case .all: return "全部同名的指令（type -a）"
        case .which: return "程式位置（which）"
        }
    }
}

enum AliasMode: String, CaseIterable, Identifiable, Sendable {
    case list, query, define, remove, run

    var id: String { rawValue }

    var title: String {
        switch self {
        case .list: return "列出全部"
        case .query: return "查詢"
        case .define: return "建立"
        case .remove: return "移除"
        case .run: return "執行"
        }
    }
}

enum VariableMode: String, CaseIterable, Identifiable, Sendable {
    case set, export, unset

    var id: String { rawValue }

    var title: String {
        switch self {
        case .set: return "設定"
        case .export: return "匯出"
        case .unset: return "移除"
        }
    }
}

enum VariableScope: String, CaseIterable, Identifiable, Sendable {
    case all, exported

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部（set）"
        case .exported: return "已匯出（env）"
        }
    }
}

enum RepeatMode: String, CaseIterable, Identifiable, Sendable {
    case last, number, prefix, containing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .last: return "上一個（!!）"
        case .number: return "編號（!5）"
        case .prefix: return "開頭是（!e）"
        case .containing: return "包含（!?字）"
        }
    }
}

enum ErrorMode: String, CaseIterable, Identifiable, Sendable {
    case discard, file, merge

    var id: String { rawValue }

    var title: String {
        switch self {
        case .discard: return "丟掉（2> /dev/null）"
        case .file: return "存到檔案（2>）"
        case .merge: return "併入輸出（2>&1）"
        }
    }
}

enum TranslateMode: String, CaseIterable, Identifiable, Sendable {
    case replace, delete, keep, squeeze

    var id: String { rawValue }

    var title: String {
        switch self {
        case .replace: return "換成"
        case .delete: return "刪除（-d）"
        case .keep: return "只保留（-cd）"
        case .squeeze: return "合併重複（-s）"
        }
    }
}

enum CompareMode: String, CaseIterable, Identifiable, Sendable {
    case all, common, onlyInput, onlyFile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部（三欄）"
        case .common: return "兩邊都有（-12）"
        case .onlyInput: return "只在前面的結果（-23）"
        case .onlyFile: return "只在檔案（-13）"
        }
    }
}

enum NetworkTool: String, CaseIterable, Identifiable, Sendable {
    case ifconfig, ip

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ifconfig: return "ifconfig"
        case .ip: return "ip addr"
        }
    }
}

enum CountMode: String, CaseIterable, Identifiable, Sendable {
    case lines, words, bytes, all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lines: return "行數（-l）"
        case .words: return "字數（-w）"
        case .bytes: return "位元組（-c）"
        case .all: return "全部"
        }
    }
}

enum UniqueMode: String, CaseIterable, Identifiable, Sendable {
    case sorted, adjacent, counted

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sorted: return "排序並去除重複（sort -u）"
        case .adjacent: return "去除相鄰的重複（uniq）"
        case .counted: return "計算次數（uniq -c）"
        }
    }
}

enum ContextMode: String, CaseIterable, Identifiable, Sendable {
    case none, after, before, both

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "只有符合的行"
        case .after: return "加上後面（-A）"
        case .before: return "加上前面（-B）"
        case .both: return "前後都加（-C）"
        }
    }
}

enum FindType: String, CaseIterable, Identifiable, Sendable {
    case any, file, directory, link

    var id: String { rawValue }

    var title: String {
        switch self {
        case .any: return "全部"
        case .file: return "檔案"
        case .directory: return "目錄"
        case .link: return "符號連結"
        }
    }
}

enum FindTimeMode: String, CaseIterable, Identifiable, Sendable {
    case any, dates, files

    var id: String { rawValue }

    var title: String {
        switch self {
        case .any: return "不限"
        case .dates: return "選日期"
        case .files: return "和檔案比較"
        }
    }
}

enum FindAction: String, CaseIterable, Identifiable, Sendable {
    case list, copy, move, remove

    var id: String { rawValue }

    var title: String {
        switch self {
        case .list: return "只列出"
        case .copy: return "複製"
        case .move: return "移動或改名"
        case .remove: return "刪除"
        }
    }
}

enum CompressTool: String, CaseIterable, Identifiable, Sendable {
    case gzip, bzip2

    var id: String { rawValue }

    var title: String {
        switch self {
        case .gzip: return "gzip（.gz）"
        case .bzip2: return "bzip2（.bz2）"
        }
    }
}

enum DateMode: String, CaseIterable, Identifiable, Sendable {
    case full, ymd, seconds, custom, convert

    var id: String { rawValue }

    var title: String {
        switch self {
        case .full: return "完整"
        case .ymd: return "年/月/日"
        case .seconds: return "Unix 秒數"
        case .custom: return "自訂格式"
        case .convert: return "換算秒數"
        }
    }
}

enum CalendarMode: String, CaseIterable, Identifiable, Sendable {
    case current, month, year

    var id: String { rawValue }

    var title: String {
        switch self {
        case .current: return "這個月"
        case .month: return "指定月份"
        case .year: return "整年"
        }
    }
}

enum RegexSyntax: String, CaseIterable, Identifiable, Sendable {
    case basic, extended, perl

    var id: String { rawValue }

    var title: String {
        switch self {
        case .basic: return "基本（BRE）"
        case .extended: return "延伸（ERE）"
        case .perl: return "Perl（PCRE）"
        }
    }
}

enum ModeWho: String, CaseIterable, Identifiable, Sendable {
    case unspecified, user, group, others, all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .unspecified: return "不指定"
        case .user: return "自己（u）"
        case .group: return "群組（g）"
        case .others: return "其他人（o）"
        case .all: return "所有人（a）"
        }
    }

    var letter: String {
        switch self {
        case .unspecified: return ""
        case .user: return "u"
        case .group: return "g"
        case .others: return "o"
        case .all: return "a"
        }
    }
}

enum ModeOperation: String, CaseIterable, Identifiable, Sendable {
    case add, remove, assign

    var id: String { rawValue }

    var title: String {
        switch self {
        case .add: return "加上（+）"
        case .remove: return "拿掉（-）"
        case .assign: return "設成（=）"
        }
    }

    var symbol: String {
        switch self {
        case .add: return "+"
        case .remove: return "-"
        case .assign: return "="
        }
    }
}

enum ScriptMode: String, CaseIterable, Identifiable, Sendable {
    case direct, bash, trace, source, dot

    var id: String { rawValue }

    var title: String {
        switch self {
        case .direct: return "直接執行（./檔名）"
        case .bash: return "用 bash 執行（bash 檔名）"
        case .trace: return "追蹤每一行（bash -x）"
        case .source: return "在目前的 shell 執行（source）"
        case .dot: return "在目前的 shell 執行（.）"
        }
    }
}
```

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。