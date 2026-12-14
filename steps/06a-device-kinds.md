請替 VisualTerminal 新增 3 種拼塊的**宣告**（第 11 章 the Linux file tree 用）。這一步**只修改這 3 個檔案**：`BlockKind.swift`、`BlockOptions.swift`、`Block.swift`。指令組裝下一步再做（`BlockCommand.swift` 已經有 `default: return nil`，新種類暫時沒有指令，這是正常的）。其他檔案都不要動，也不要輸出。

原本的程式碼（17＋9 種拼塊、所有欄位與函式）一律**保持原樣**，只加新的東西。

## 一、BlockKind.swift

### 1. 新增 3 個 case（加在最後一行 `case text, saveToFile, …, rename` 的下一行）
```swift
case copyBytes, byteDump, terminalDevice
```

### 2. 各屬性
| case | category | isSource | isWrite | title | symbol | summary |
|---|---|---|---|---|---|---|
| `copyBytes` | `.file` | true | true | 複製位元組（dd） | `square.stack.3d.down.right` | 從來源複製固定大小的資料到檔案 |
| `byteDump` | `.file` | true | false | 位元組內容（od） | `number.square` | 逐位元組顯示檔案內容（八進位、字元或十六進位） |
| `terminalDevice` | `.source` | true | false | 終端機裝置 | `apple.terminal` | 顯示這個分頁的終端機裝置（tty、who am i），可以接收其他分頁送來的文字 |

- `isNavigation`、`isSink` 對這 3 種都是 false（原本的寫法已經會回傳 false，不用改）。
- `category`、`isSource`、`isWrite`、`title`、`symbol`、`summary` 都是現有的 `switch`：把新 case 加進對應的分支或新增分支。

### 3. 新增屬性 `isTerminal`（放在 `isSink` 的下面）
```swift
/// 要用終端機裝置（pty）執行，而且只能單獨使用
var isTerminal: Bool {
    self == .terminalDevice
}
```

## 二、BlockOptions.swift

在檔案最後（`DirectoryAction` 的後面）新增：
```swift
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

## 三、Block.swift

### 1. 新增 4 個欄位（加在 `var onlyAtEnd = true` 的下一行，依這個順序）
```swift
var source = ""                    // 複製位元組的來源（dd 的 if=）；目的地用原本的 path
var blockSize = 512                // 複製位元組的區塊大小（bs=）；次數用原本的 count
var byteFormat: ByteFormat = .octal
var keepOpen = true                // 終端機裝置：顯示之後保持開啟，接收其他分頁送來的文字
```

### 2. `init(kind:)`
原本的 `if kind == .containerLogs { self.count = 100 }` 保留，在它後面加：
```swift
if kind == .copyBytes {
    self.count = 1
}
```
（`blockSize` 的預設 512 不用在 init 裡設定。）

### 3. 其他
`cleanedPaths`、`heredocTrailer`、`directoryAction`、`displayCommand` 都不要改。

請輸出 3 個完整檔案，每個檔案前一行寫 `// File: 檔名.swift`。
