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
（無）

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。