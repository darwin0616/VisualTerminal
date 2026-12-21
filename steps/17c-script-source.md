VisualTerminal 新增了「執行 script」拼塊（`.runScript`，欄位 `scriptMode: ScriptMode`，`.source` 與 `.dot` 是在目前的 shell 執行）。source 之後，script 設定的變數要留下來：核心已經有 `ShellSession.runLine(_:input:variables:sourcing:)`，`sourcing: true` 時會在結束時回報 script 新增、改變或移除的變數。**只修改這 2 個檔案**：`Pipeline.swift`、`WorkspaceModel.swift`，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

## 一、Pipeline.swift
在 `pipelineVariableNames` 的下面新增：
```swift
/// 有沒有在目前的 shell 執行 script（source 或 .，第 23 章）：有的話結束時要記住 script 改變的變數
func pipelineSources(_ blocks: [Block]) -> Bool {
    blocks.contains { $0.kind == .runScript && ($0.scriptMode == .source || $0.scriptMode == .dot) }
}
```

## 二、WorkspaceModel.swift
1. `executeShellCommand` 的參數最後加上 `sourcing: Bool = false`。
2. 裡面的 `if line || !names.isEmpty {` 改成 `if line || !names.isEmpty || sourcing {`；這個 if 裡的 2 個 `shell.runLine(…)` 都在最後加上參數 `sourcing: sourcing`（例如 `shell.runLine(cmd, variables: names, sourcing: sourcing)`）。
3. `execute()` 裡呼叫 `executeShellCommand(…)` 的地方，在 `variables: pipelineVariableNames(blocks)` 後面加上 `, sourcing: pipelineSources(blocks)`。

其他地方都不用改：執行結束後原本就會把 `shell.variables` 同步到畫面。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
