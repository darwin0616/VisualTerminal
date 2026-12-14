前兩步完成了 3 種新拼塊與它們的指令，驗收通過。這一步讓工作區能執行「終端機裝置」。**只修改 `WorkspaceModel.swift`**，其他檔案都不要動，也不要輸出。

## 可以使用的 API（已完成，不要修改）
```swift
// Pipeline.swift
func pipelineIsTerminal(_ blocks: [Block]) -> Bool   // 整條管線就是一塊「終端機裝置」
// BlockKind.swift
kind.isTerminal: Bool                                  // 只有 terminalDevice 是 true
// VisualTerminalCore：ShellSession
func run(_ command: String) -> AsyncThrowingStream<SSHOutput, Error>             // 原本用的
func runInTerminal(_ command: String) -> AsyncThrowingStream<SSHOutput, Error>  // 新的：在終端機裝置（pty）裡執行，事件型別相同
```

## 要改的地方

### 1. `add(_:)`：終端機裝置和寫入拼塊一樣只能單獨使用
- 原本有 3 處判斷「第一塊是目錄操作或寫入拼塊」：`first.kind.isNavigation || first.kind.isWrite`。3 處都改成 `first.kind.isNavigation || first.kind.isWrite || first.kind.isTerminal`。
- 原本的 `if kind.isNavigation || kind.isWrite { blocks = [block]; return }` 改成 `if kind.isNavigation || kind.isWrite || kind.isTerminal { … }`。
- 結果：
  - 加入終端機裝置 → 只剩這一塊。
  - 終端機裝置後面不能加過濾、不能加存到檔案。
  - 之後加入其他資料來源 → 取代成只有那一塊。

### 2. `run()` 與 `executeShellCommand`
- `executeShellCommand(_ cmd: String, directory: String)` 多一個參數：`executeShellCommand(_ cmd: String, directory: String, terminal: Bool = false)`。
- 裡面的 `for try await event in shell.run(cmd)` 改成：`terminal` 是 true 時用 `shell.runInTerminal(cmd)`，否則照舊用 `shell.run(cmd)`。其他（紀錄、輸出、結束碼、停止、20 萬字截斷）都不變。
- `run()` 最後一行 `executeShellCommand(cmd, directory: cwdDisplay)` 改成 `executeShellCommand(cmd, directory: cwdDisplay, terminal: pipelineIsTerminal(blocks))`。
- 終端機裝置不是寫入拼塊，所以不需要確認（`pipelineIsWrite` 是 false，原本的流程就會直接執行）。
- `confirmRun()` 不用改（寫入拼塊不會是終端機裝置）。

### 3. 其他
`move`、`remove`、`stop`、`start`、`pendingIsDestructive`、目錄操作都不要改。

請輸出完整的 `WorkspaceModel.swift`，前一行寫 `// File: WorkspaceModel.swift`。
