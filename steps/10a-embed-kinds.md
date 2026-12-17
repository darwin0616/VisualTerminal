請替 VisualTerminal 新增 2 種拼塊的**宣告**（第 15 章 shell embedding and options 用）。這一步**只修改這 2 個檔案**：`BlockKind.swift`、`BlockOptions.swift`。指令、規則、畫面之後的步驟再做（其他檔案的 `switch` 已經有暫時的 `default`）。其他檔案都不要動，也不要輸出。

原本的程式碼（8 個分類、41 種拼塊、所有屬性、所有選項）一律**保持原樣**，只加新的東西。

## 一、BlockKind.swift
新增 2 個 case（加在 `case variable, listVariables, childShell` 的下一行）：
```swift
case embed, unboundCheck
```

| case | category | isSource | title | symbol | summary |
|---|---|---|---|---|---|
| `embed` | `.control` | false | 內嵌 $( ) | `curlybraces` | 左邊整段先在子 shell 執行，結果當成右邊指令的參數 |
| `unboundCheck` | `.shell` | false | 檢查變數 | `exclamationmark.questionmark` | 使用不存在的變數時顯示錯誤（set -u） |

- `connectorSymbol` 加一個分支：`case .embed: return "$( )"`（所以 `isConnector` 會是 true）。
- `isSession` 再加上 `|| self == .unboundCheck`。
- `isNavigation`、`isWrite`、`isSink`、`isTerminal` 都是 false（原本的寫法已經會回傳 false，不用改）。

新增一個屬性（放在 `connectorSymbol` 的下面）：
```swift
/// 可以接在「內嵌 $( )」後面，把內嵌的結果當成參數
var acceptsEmbedded: Bool {
    switch self {
    case .text, .listDirectory, .readFile, .fileType: return true
    default: return false
    }
}
```

## 二、BlockOptions.swift
`DirectoryAction` 在 `case trace(Bool) …` 的下一行新增：
```swift
case nounset(Bool)           // true：set -u；false：set +u
```

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
