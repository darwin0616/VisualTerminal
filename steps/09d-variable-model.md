請讓 VisualTerminal 的工作區支援變數、子 shell 與自訂的提示字元（第 14 章）。**只修改 `WorkspaceModel.swift`**，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解）一律保持原樣。

核心與管線已經有：
- `ShellSession.runLine(_ command: String, input: AsyncStream<String>? = nil, variables: [String] = []) -> AsyncThrowingStream<SSHOutput, Error>`
- `ShellSession.variables: [ShellVariable]`（目前設定過的變數）
- `ShellSession.promptRequest() -> (@Sendable () async -> String?)?`：沒設定過 PS1 時是 nil；有的話回傳一個函式，呼叫後得到展開的提示字元。**要在執行指令之前呼叫 `promptRequest()`**，因為它會記住當時的位置。
- `pipelineVariableNames(_ blocks: [Block]) -> [String]`

## 1. LogEntry
在 `var background = false` 的下一行新增：
```swift
var prompt: String?      // 設定過 PS1 時的提示字元；nil 時顯示「目錄 $」
```

## 2. WorkspaceModel 的新屬性
在 `var trace = false` 的下一行新增 `var variables: [ShellVariable] = []`。

## 3. 讀取提示字元
新增一個方法（放在 `appendOutput` 的前面）：
```swift
/// 設定過 PS1 時，取得這一筆紀錄的提示字元。要在執行指令之前呼叫（用執行前的位置）
private func loadPrompt(for id: UUID) {
    guard let request = shell?.promptRequest() else { return }
    Task { [weak self] in
        guard let text = await request() else { return }
        guard let self, let idx = self.log.firstIndex(where: { $0.id == id }) else { return }
        self.log[idx].prompt = text
    }
}
```
在 3 個地方呼叫，都是在 `log.append(entry)` 與 `let entryID = entry.id` 之後、開始執行之前：`run()` 裡的目錄操作、`executeShellCommand`、`executeInBackground`。

## 4. 執行時記住變數
1. `execute()`：呼叫 `executeShellCommand` 時多傳一個參數 `variables: pipelineVariableNames(blocks)`。
2. `executeShellCommand` 多一個參數 `variables names: [String] = []`（放在最後）。
   - 判斷 `if line {` 改成 `if line || !names.isEmpty {`。
   - 這個分支裡的兩個 `shell.runLine(…)` 都加上 `variables: names`（有輸入的是 `shell.runLine(cmd, input: stream, variables: names)`）。
   - 結束時更新 `self.cwdDisplay` 的地方，同時更新 `self.variables = shell.variables`。

## 5. 加入拼塊的規則（`add(_:)`）
「變數」與「子 shell」的規則和「別名」相同：
1. 加「背景執行」時的檢查：已有 `.variable` 或 `.childShell` 也不能加（和 `.alias` 一起判斷）。
2. `if kind.isTerminal || kind == .traceExpansion || kind == .directoryStack || kind == .alias {` 的條件再加上 `kind == .variable || kind == .childShell`。
它們可以放在一行多個指令裡，所以其他判斷不要加。

請輸出完整的 `WorkspaceModel.swift`，前一行寫 `// File: WorkspaceModel.swift`。
