前三步完成了 4 種新拼塊（拆解參數、指令類型、別名、顯示展開）的宣告、欄位與指令。這一步讓工作區能**執行別名與 set -x 的操作**，並讓執行中的指令**接收鍵盤輸入**（回答 `rm -i` 的詢問）。**只修改 `WorkspaceModel.swift`**，其他檔案都不要動，也不要輸出。

## 可以使用的 API（已完成，不要修改）
```swift
// Pipeline.swift
func pipelineAction(_ blocks: [Block]) -> DirectoryAction?     // 現在也會回傳 .alias、.unalias、.trace
func pipelineAcceptsInput(_ blocks: [Block]) -> Bool            // 有刪除或執行別名：要保持鍵盤輸入開啟
// BlockKind.swift
kind.isSession: Bool                                            // alias、traceExpansion：只能單獨使用
// BlockOptions.swift
enum DirectoryAction { case cd(DirectoryTarget), pushd(String), popd, alias(String, String), unalias(String), trace(Bool) }
// VisualTerminalCore：ShellSession
func defineAlias(_ name: String, _ value: String) async throws -> (stdout: String, stderr: String, exitCode: Int32?)
func removeAlias(_ name: String) async throws -> (stdout: String, stderr: String, exitCode: Int32?)
func setTrace(_ on: Bool)
var aliases: [ShellAlias] { get }        // ShellAlias 有 name、value、definition
var trace: Bool { get }
func run(_ command: String, input: AsyncStream<String>) -> AsyncThrowingStream<SSHOutput, Error>
    // input 的每段文字送到指令的 stdin；input 結束（finish）時送出 EOF
```

## 要改的地方

### 1. `add(_:)`：別名、顯示展開和終端機裝置一樣只能單獨使用
- 原本有 3 處判斷 `first.kind.isNavigation || first.kind.isWrite || first.kind.isTerminal`，3 處都加上 `|| first.kind.isSession`。
- 原本的 `if kind.isNavigation || kind.isWrite || kind.isTerminal { blocks = [block]; return }` 加上 `|| kind.isSession`。

### 2. 新增 4 個屬性（放在 `var cwdDisplay` 的下一行）
```swift
var aliases: [ShellAlias] = []     // 工作階段目前的別名（畫面顯示、選擇要執行或移除的別名）
var trace = false                  // 工作階段是否開啟 set -x
var acceptsInput = false           // 執行中的指令可以接收鍵盤輸入
private var inputContinuation: AsyncStream<String>.Continuation?
```

### 3. `executeDirectoryAction`：處理 3 個新操作
- 拿掉暫時的 `default: break` 與它上面的註解，改成：
```swift
case .alias(let name, let value):
    let r = try await shell.defineAlias(name, value)
    setOutput(r.stdout + r.stderr, exitCode: r.exitCode ?? 1, to: entryID)
case .unalias(let name):
    let r = try await shell.removeAlias(name)
    setOutput(r.stdout + r.stderr, exitCode: r.exitCode ?? 1, to: entryID)
case .trace(let on):
    shell.setTrace(on)
    setOutput(on ? "之後的指令會先顯示展開後的結果（+ 開頭的行）\n" : "不再顯示展開的結果\n", exitCode: 0, to: entryID)
```
- 原本 `do/catch` 後面的 `cwdDisplay = shell.displayCwd` 下一行加：
```swift
aliases = shell.aliases
trace = shell.trace
```

### 4. 鍵盤輸入
- `executeShellCommand` 多一個參數：`executeShellCommand(_ cmd: String, directory: String, terminal: Bool = false, input: Bool = false)`。
- 原本在 Task 裡的 `let events = terminal ? shell.runInTerminal(cmd) : shell.run(cmd)` 刪掉，改成在 **`runTask = Task {` 之前**（主執行緒上）建立：
```swift
let events: AsyncThrowingStream<SSHOutput, Error>
if terminal {
    events = shell.runInTerminal(cmd)
} else if input {
    let (stream, continuation) = AsyncStream.makeStream(of: String.self)
    inputContinuation = continuation
    acceptsInput = true
    events = shell.run(cmd, input: stream)
} else {
    events = shell.run(cmd)
}
```
  Task 裡照舊 `for try await event in events`，其他（紀錄、輸出、結束碼、停止、20 萬字截斷）都不變。
- `run()` 最後一行改成：`executeShellCommand(cmd, directory: cwdDisplay, terminal: pipelineIsTerminal(blocks), input: pipelineAcceptsInput(blocks))`
- `confirmRun()` 的 `executeShellCommand(cmd, directory: cwdDisplay)` 改成：`executeShellCommand(cmd, directory: cwdDisplay, input: pipelineAcceptsInput(blocks))`
- 新增 2 個函式（放在 `stop()` 的上面）：
```swift
/// 把一行回答送給執行中的指令（後面自動加換行），並記在輸出紀錄（和終端機一樣會顯示打的字）
func sendInput(_ text: String) {
    guard acceptsInput, let continuation = inputContinuation else { return }
    continuation.yield(text + "\n")
    if let idx = log.lastIndex(where: { $0.running }) {
        appendOutput(text + "\n", to: log[idx].id)
    }
}

/// 結束鍵盤輸入（像按 Ctrl-D）
func endInput() {
    inputContinuation?.finish()
    inputContinuation = nil
    acceptsInput = false
}
```
- `stop()` 與 `finish(_:)` 的第一行都加上 `endInput()`（指令結束或停止時，鍵盤輸入也一起結束）。

### 5. 其他
`move`、`remove`、`start`、`loadContainers`、`pendingIsDestructive`、目錄操作的 3 個分支都不要改。

請輸出完整的 `WorkspaceModel.swift`，前一行寫 `// File: WorkspaceModel.swift`。
