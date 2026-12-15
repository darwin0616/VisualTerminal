請替 VisualTerminal 新增 4 種拼塊與 1 個分類的**宣告**（第 12 章 commands and arguments 用）。這一步**只修改這 2 個檔案**：`BlockKind.swift`、`BlockOptions.swift`。欄位、指令、畫面之後的步驟再做（其他檔案的 `switch` 已經有暫時的 `default`，新種類暫時沒有指令，這是正常的）。其他檔案都不要動，也不要輸出。

原本的程式碼（6 個分類、29 種拼塊、所有屬性）一律**保持原樣**，只加新的東西。

## 一、BlockKind.swift

### 1. 新的分類 `shell`
`BlockCategory` 的 case 改成（`shell` 加在最後）：
```swift
case source, filter, output, file, directory, help, shell
```
`title` 加一個分支：`case .shell: return "Shell 設定"`。

### 2. 新增 4 個 case（加在最後一行 `case copyBytes, byteDump, terminalDevice` 的下一行）
```swift
case splitArguments, commandType, alias, traceExpansion
```

### 3. 各屬性
| case | category | isSource | title | symbol | summary |
|---|---|---|---|---|---|
| `splitArguments` | `.help` | true | 拆解參數 | `text.word.spacing` | 看 shell 把一行參數拆成幾個（引號、空白、反斜線的效果） |
| `commandType` | `.help` | true | 指令類型 | `questionmark.square` | 查詢指令是內建、別名還是程式，以及放在哪裡（type、which） |
| `alias` | `.shell` | true | 別名 | `tag` | 列出、查詢、建立、移除或執行指令的別名（alias） |
| `traceExpansion` | `.shell` | false | 顯示展開 | `eye` | 執行前先顯示 shell 展開後的指令（set -x） |

- 4 種的 `isNavigation`、`isWrite`、`isSink`、`isTerminal` 都是 false（原本的寫法已經會回傳 false，不用改）。
- `category`、`isSource`、`title`、`symbol`、`summary` 都是現有的 `switch`：把新 case 加進對應的分支或新增分支。

### 4. 新增屬性 `isSession`（放在 `isTerminal` 的下面）
```swift
/// 改變工作階段的設定（別名、set -x），只能單獨使用
var isSession: Bool {
    self == .alias || self == .traceExpansion
}
```

## 二、BlockOptions.swift

### 1. `DirectoryAction` 加 3 個 case
`DirectoryAction` 現在是「由工作階段處理的操作」，不只是目錄。改成：
```swift
/// 由工作階段（ShellSession）處理、不是直接執行 shell 指令的操作：目錄、別名、set -x
enum DirectoryAction: Equatable, Sendable {
    case cd(DirectoryTarget)
    case pushd(String)
    case popd
    case alias(String, String)   // 建立別名：名稱、內容
    case unalias(String)         // 移除別名
    case trace(Bool)             // true：set -x；false：set +x
}
```

### 2. 在檔案最後（`ByteFormat` 的後面）新增 2 個 enum
```swift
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
```

請輸出 2 個完整檔案，每個檔案前一行寫 `// File: 檔名.swift`。

【目前專案的檔案】
```swift
// File: BlockKind.swift
// File: BlockKind.swift
// 拼塊的分類與種類（名稱、圖示、說明、性質）
import Foundation
import VisualTerminalCore

enum BlockCategory: String, CaseIterable, Identifiable, Sendable {
    case source, filter, output, file, directory, help

    var id: String { rawValue }

    var title: String {
        switch self {
        case .source: return "資料來源"
        case .filter: return "過濾與處理"
        case .output: return "輸出"
        case .file: return "檔案"
        case .directory: return "目錄"
        case .help: return "說明"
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

    var id: String { rawValue }

    var category: BlockCategory {
        switch self {
        case .containerList, .containerLogs, .readFile, .text: return .source
        case .search, .replace, .head, .tail, .countLines, .sort, .unique: return .filter
        case .saveToFile: return .output
        case .fileType, .download, .touchFile, .copy, .move, .remove, .rename, .copyBytes, .byteDump: return .file
        case .currentDirectory, .listDirectory, .changeDirectory, .directoryStack, .makeDirectory, .removeDirectory: return .directory
        case .manual: return .help
        case .terminalDevice: return .source
        }
    }

    var isSource: Bool {
        switch self {
        case .containerList, .containerLogs, .readFile, .text,
             .currentDirectory, .listDirectory, .makeDirectory, .removeDirectory, .manual,
             .fileType, .download, .touchFile, .copy, .move, .remove, .rename,
             .copyBytes, .byteDump, .terminalDevice:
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
    case all, reverse, head, tail, follow, strings, pager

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

enum DirectoryAction: Equatable, Sendable {
    case cd(DirectoryTarget)
    case pushd(String)
    case popd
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
```

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。