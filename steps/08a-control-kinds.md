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
