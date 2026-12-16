請替 VisualTerminal 新增 5 種拼塊與 1 個分類的**宣告**（第 13 章 control operators 用）。這一步**只修改 `BlockKind.swift`**。指令、規則、畫面之後的步驟再做（其他檔案的 `switch` 已經有暫時的 `default`）。其他檔案都不要動，也不要輸出。

原本的程式碼（7 個分類、33 種拼塊、所有屬性）一律**保持原樣**，只加新的東西。

## 1. 新的分類 `control`
`BlockCategory` 的 case 改成（`control` 加在最後）：
```swift
case source, filter, output, file, directory, help, shell, control
```
`title` 加一個分支：`case .control: return "控制運算子"`。

## 2. 新增 5 個 case（加在 `case splitArguments, commandType, alias, traceExpansion` 的下一行）
```swift
case thenAlways, thenSuccess, thenFailure, background, wait
```

## 3. 各屬性
| case | category | isSource | title | symbol | summary |
|---|---|---|---|---|---|
| `thenAlways` | `.control` | false | 然後（;） | `arrow.right` | 前一段結束後，不管成功或失敗都執行下一段 |
| `thenSuccess` | `.control` | false | 成功才（&&） | `checkmark.circle` | 前一段成功（結束碼 0）才執行下一段 |
| `thenFailure` | `.control` | false | 失敗才（\|\|） | `xmark.circle` | 前一段失敗（結束碼不是 0）才執行下一段 |
| `background` | `.control` | false | 背景執行（&） | `moon` | 放在最後：不等這一行結束，可以馬上執行別的指令 |
| `wait` | `.control` | true | 等待（sleep） | `hourglass` | 暫停指定的秒數 |

（表格裡的 `\|\|` 是兩個直線字元，Swift 字串請寫 `"失敗才（||）"`。）

- `isNavigation`、`isWrite`、`isSink`、`isTerminal`、`isSession` 都是 false（原本的寫法已經會回傳 false，不用改）。

## 4. 新增 2 個屬性（放在 `isSession` 的下面）
```swift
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
    default: return nil
    }
}
```
`background` 不是連接拼塊（它後面不能再接東西）。

請輸出完整的 `BlockKind.swift`，前一行寫 `// File: BlockKind.swift`。

【目前專案的檔案】
```swift
// File: BlockKind.swift
// File: BlockKind.swift
// 拼塊的分類與種類（名稱、圖示、說明、性質）
import Foundation
import VisualTerminalCore

enum BlockCategory: String, CaseIterable, Identifiable, Sendable {
    case source, filter, output, file, directory, help, shell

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

    var id: String { rawValue }

    var category: BlockCategory {
        switch self {
        case .containerList, .containerLogs, .readFile, .text: return .source
        case .search, .replace, .head, .tail, .countLines, .sort, .unique: return .filter
        case .saveToFile: return .output
        case .fileType, .download, .touchFile, .copy, .move, .remove, .rename, .copyBytes, .byteDump: return .file
        case .currentDirectory, .listDirectory, .changeDirectory, .directoryStack, .makeDirectory, .removeDirectory: return .directory
        case .manual, .splitArguments, .commandType: return .help
        case .alias, .traceExpansion: return .shell
        case .terminalDevice: return .source
        }
    }

    var isSource: Bool {
        switch self {
        case .containerList, .containerLogs, .readFile, .text,
             .currentDirectory, .listDirectory, .makeDirectory, .removeDirectory, .manual,
             .fileType, .download, .touchFile, .copy, .move, .remove, .rename,
             .copyBytes, .byteDump, .terminalDevice,
             .splitArguments, .commandType, .alias:
            return true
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
        case .makeDirectory, .removeDirectory, .saveToFile, .download, .touchFile, .copy, .move, .remove, .rename, .copyBytes: return true
        default: return false
        }
    }

    var isSink: Bool {
        self == .saveToFile
    }

    /// 要用終端機裝置（pty）執行，而且只能單獨使用
    var isTerminal: Bool {
        self == .terminalDevice
    }

    /// 改變工作階段的設定（別名、set -x），只能單獨使用
    var isSession: Bool {
        self == .alias || self == .traceExpansion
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
        case .unique: return "list.remove"
        case .currentDirectory: return "location"
        case .listDirectory: return "list.bullet"
        case .changeDirectory: return "arrow.right.circle"
        case .directoryStack: return "stack"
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
        }
    }
}
```

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。