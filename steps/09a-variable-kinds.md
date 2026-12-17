請替 VisualTerminal 新增 3 種拼塊的**宣告**（第 14 章 shell variables 用）。這一步**只修改這 2 個檔案**：`BlockKind.swift`、`BlockOptions.swift`。指令、規則、畫面之後的步驟再做（其他檔案的 `switch` 已經有暫時的 `default`）。其他檔案都不要動，也不要輸出。

原本的程式碼（8 個分類、38 種拼塊、所有屬性、所有選項）一律**保持原樣**，只加新的東西。

## 一、BlockKind.swift
新增 3 個 case（加在 `case thenAlways, thenSuccess, thenFailure, background, wait` 的下一行）：
```swift
case variable, listVariables, childShell
```

| case | category | isSource | isSession | title | symbol | summary |
|---|---|---|---|---|---|---|
| `variable` | `.shell` | true | true | 變數 | `dollarsign.circle` | 設定、匯出或移除 shell 變數（x=42、export、unset） |
| `listVariables` | `.shell` | true | false | 變數清單 | `list.bullet.rectangle` | 列出全部的變數（set）或已匯出的變數（env） |
| `childShell` | `.shell` | true | true | 子 shell（bash） | `macwindow.on.rectangle` | 啟動另一個 shell，在輸入欄打指令，看得到哪些變數 |

- `isSession` 改成：`self == .alias || self == .traceExpansion || self == .variable || self == .childShell`。註解改成 `/// 改變工作階段的設定（別名、set -x、變數）或啟動子 shell，一段裡只能單獨使用`。
- `isNavigation`、`isWrite`、`isSink`、`isTerminal`、`isConnector` 都是 false（原本的寫法已經會回傳 false，不用改）。

## 二、BlockOptions.swift
在檔案最後新增 2 個 enum，寫法和檔案裡的 `AliasMode` 相同（`String, CaseIterable, Identifiable, Sendable`，有 `id` 與 `title`）：

| enum | case → title |
|---|---|
| `VariableMode` | `set` → 設定、`export` → 匯出、`unset` → 移除 |
| `VariableScope` | `all` → 全部（set）、`exported` → 已匯出（env） |

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`。
