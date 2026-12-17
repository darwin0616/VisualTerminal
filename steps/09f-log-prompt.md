請讓 VisualTerminal 的輸出紀錄顯示自訂的提示字元（第 14 章的 PS1）。**只修改 `OutputLogView.swift`**，其他檔案都不要動，也不要輸出。沒有提到的程式碼一律保持原樣。

`LogEntry` 已經有 `prompt: String?`：設定過 PS1 時是展開後的提示字元，例如 `09:30:12 tester@web ~$ `（最後通常已經有 `$` 和空白）；沒設定過時是 nil。

## 1. `LogEntryView` 的 `promptText`
- `entry.prompt` 不是 nil 時：先放提示字元（`AttributedString(prompt)`，顏色 `.secondary`），再放 `entry.command`（顏色 `.green`）。**不要**再加目錄，也**不要再加 `"$ "`**。
- `entry.prompt` 是 nil 時：和原本完全相同（目錄＋`"$ "`＋指令）。

## 2. 輸入欄的提示文字
`TextField("輸入回答，例如 y，按 Return 送出", …)` 的文字改成 `"輸入回答或指令，按 Return 送出"`。

請輸出完整的 `OutputLogView.swift`，前一行寫 `// File: OutputLogView.swift`。
