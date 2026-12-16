請讓 VisualTerminal 的工作區支援「一行多個指令」與「背景執行」（第 13 章）。**只修改這 2 個檔案**：`WorkspaceModel.swift`、`WorkspaceTabs.swift`，其他檔案都不要動，也不要輸出。沒有提到的地方保持原樣。

`Pipeline.swift` 已經有這些函式可以用：`pipelineRunsInBackground(_:) -> Bool`、`pipelineIsLine(_:) -> Bool`（兩段以上）、`activeSegmentRange(_:) -> Range<Int>`（最後一段的範圍）、`pipelineRunCommand(_:) -> String?`（不含最後的 `&`）、`pipelineCommand(_:) -> String?`（含 `&`，顯示用）、`pipelineIsDestructive(_:) -> Bool`、`pipelineNormalized(_:) -> [Block]`。`BlockKind` 有 `isConnector`。
`ShellSession` 有 `func runLine(_ command: String, input: AsyncStream<String>? = nil) -> AsyncThrowingStream<SSHOutput, Error>`：執行一行多個指令，結束後 `shell.displayCwd` 會是新的位置。

## 一、LogEntry
新增 `var background = false`（在背景執行）。

## 二、WorkspaceModel

### 1. `add(_ kind:)`
**(a) 連接拼塊**（`kind.isConnector`）：
- `blocks` 是空的，或最後一塊是 `.background` → 不做事。
- 有任何一塊是終端機裝置（`isTerminal`）、`.traceExpansion`、`.directoryStack` → 不做事（這些只能單獨使用）。
- 最後一塊已經是連接拼塊 → 換成新的連接拼塊。
- 其他 → 加在最後。

**(b) `.background`**：
- `blocks` 是空的、最後一塊是連接拼塊或已經是 `.background` → 不做事。
- 有任何一塊是終端機裝置、`.traceExpansion`、`.directoryStack`、`.alias` → 不做事。
- 其他 → 加在最後。

**(c) 其他拼塊**：原本的規則只套用在**最後一段**。請把原本 `add` 的內容搬到一個新的函式，規則完全不變，只是改成對傳入的清單操作並回傳結果：
```swift
/// 把一塊加進一段（一條管線）裡，回傳新的一段
private func adding(_ block: Block, to segment: [Block]) -> [Block]
```
（原本「不做事」的地方回傳原本的 `segment`。）然後 `add` 做：
- `let range = activeSegmentRange(blocks)`，`before = blocks[..<range.lowerBound]`，`after = blocks[range.upperBound...]`（after 最多只有「背景執行」一塊）。
- `before` 不是空的，而且 `kind` 是終端機裝置、`.traceExpansion`、`.directoryStack` → 不做事。
- `kind` 是終端機裝置、`.traceExpansion`、`.directoryStack`、`.alias` → `after` 改成空的。
- `blocks = before + adding(block, to: Array(blocks[range])) + after`。

### 2. `remove(_ id:)`
移除之後再整理：`blocks = pipelineNormalized(blocks)`。

### 3. 移動
新增並讓 `move` 使用它：
```swift
/// 這一塊能不能往上／往下移：只有過濾拼塊可以，而且只能在自己的那一段裡，不能移到第一塊（資料來源）或存到檔案的位置
func canMove(_ id: UUID, up: Bool) -> Bool
```
判斷：這一塊的 `kind.category == .filter`；目標位置在清單範圍內，而且目標位置那一塊也是 `.filter`。`move` 改成：`canMove` 是 false 就不做事，否則 `swapAt`。

### 4. 新增 `func clearBlocks()`：`blocks = []`。

### 5. `pendingIsDestructive`
改成 `pendingConfirmation != nil && pipelineIsDestructive(blocks)`。

### 6. `run()` 與 `confirmRun()`
- `run()` 的前半（`pipelineAction`、寫入時設定 `pendingConfirmation = pipelineCommand(blocks)`）不變。
- 兩個函式真正執行時，都改成呼叫同一個新的函式 `private func execute()`：
  - `guard let runCommand = pipelineRunCommand(blocks), let display = pipelineCommand(blocks) else { return }`
  - `pipelineRunsInBackground(blocks)` → `executeInBackground(runCommand, display: display)`
  - 否則 → `executeShellCommand(runCommand, directory: cwdDisplay, terminal: pipelineIsTerminal(blocks), line: pipelineIsLine(blocks), input: pipelineAcceptsInput(blocks))`
- `confirmRun()` 原本的 guard（有 `pendingConfirmation`、清成 nil、`!isRunning`）都保留。

### 7. `executeShellCommand` 新增參數 `line: Bool = false`（放在 `terminal` 後面）
`line` 是 true 時改用 `shell.runLine(cmd, input: stream)`（`input` 是 true）或 `shell.runLine(cmd)`。Task 裡迴圈結束後、`finish(entryID)` 之前加一行 `if !Task.isCancelled { self.cwdDisplay = shell.displayCwd }`。

### 8. 背景執行
```swift
private var backgroundTasks: [UUID: Task<Void, Never>] = [:]

/// 有背景的指令還在執行
var hasBackground: Bool   // log 裡有 running && background 的紀錄

/// 在背景執行：不影響 isRunning，可以馬上執行別的指令
private func executeInBackground(_ cmd: String, display: String)

/// 停止一個背景的指令
func stopBackground(_ id: UUID)

/// 全部停止（關閉分頁、中斷連線時）：執行中的指令與所有背景的指令
func stopAll()
```
- `executeInBackground`：建立 `LogEntry(command: display, directory: cwdDisplay)`，`background = true`，加到 `log`；用 `shell.run(cmd)` 取得輸出；`backgroundTasks[entryID] = Task { … }`，處理輸出、結束碼與錯誤的方式和 `executeShellCommand` 相同（請抽成共用的 `private func consume(_ events: AsyncThrowingStream<SSHOutput, Error>, entryID: UUID) async`）。結束後把這一筆的 `running` 設成 false，並移除 `backgroundTasks[entryID]`。**不可以**改 `isRunning`、`runTask`，也不可以呼叫 `finish` 或 `endInput`。
- `stopBackground`：只處理 `running && background` 的紀錄：取消 Task、從 `backgroundTasks` 移除、`stopped = true`、`running = false`。
- `stopAll`：`isRunning` 時呼叫 `stop()`，再對每個執行中的背景紀錄呼叫 `stopBackground`。

### 9. 其他要配合的地方
- `stop()` 與 `sendInput` 裡的 `log.lastIndex(where: { $0.running })` 都改成 `{ $0.running && !$0.background }`。
- `clearLog()` 改成只清掉已經結束的：`log.removeAll { !$0.running }`（執行中的要留著才能停止）。
- `finish(_ id:)`：開頭改成先找到這一筆，**找不到或 `running` 已經是 false 就直接 return**，之後才 `endInput()` 並設定狀態（避免已經停止的指令太晚結束時，影響下一個正在執行的指令）。

## 三、WorkspaceTabs
- `close(_:)`：原本「執行中才 `stop()`」改成一律呼叫 `tab.stopAll()`。
- 其他不變（`anyRunning` 仍然只看 `isRunning`）。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`。
