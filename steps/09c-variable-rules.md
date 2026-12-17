請替 VisualTerminal 的管線規則加上「變數」與「子 shell」（第 14 章）。**只修改 `Pipeline.swift`**，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解）一律保持原樣。

## 1. 背景執行的限制
`lineParts` 裡 `if isBackground { … }` 的迴圈中，再加一個檢查：某一段有「變數」或「子 shell」（`$0.kind == .variable || $0.kind == .childShell`）時回傳 nil。背景執行時變數不會留下來，子 shell 也不能輸入。

## 2. `pipelineAcceptsInput`
除了原本的「刪除」與「執行別名」，有「子 shell」（`.childShell`）時也回傳 true。背景執行時仍然一律 false。

## 3. 新增一個函式（放在 `pipelineAcceptsInput` 的後面）
```swift
/// 這一行會設定、匯出或移除的變數名稱（去掉前後空白；不合法的名稱不列入），執行後由工作階段記住它們的值
func pipelineVariableNames(_ blocks: [Block]) -> [String]
```
依序取出 `kind == .variable` 的拼塊的 `variableName`，去掉前後空白，只保留 `ShellSession.isValidVariableName(_:)` 是 true 的。

請輸出完整的 `Pipeline.swift`，前一行寫 `// File: Pipeline.swift`。
