VisualTerminal 的「執行 script」拼塊（`.runScript`）執行時，script 可能用 `read` 詢問，要能用鍵盤輸入回答。**只修改 `Pipeline.swift`**，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

`pipelineAcceptsInput` 的 `blocks.contains { … }` 條件最後加上 `|| $0.kind == .runScript`（script 可能用 read 詢問，執行時要能輸入回答）。

請輸出完整的 1 個檔案，前一行寫 `// File: Pipeline.swift`（檔案內容裡不要再重複這一行）。
