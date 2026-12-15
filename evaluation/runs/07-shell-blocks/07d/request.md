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

【目前專案的檔案】
```swift
// File: WorkspaceModel.swift
// File: WorkspaceModel.swift
import Foundation
import VisualTerminalCore

struct LogEntry: Identifiable {
    let id: UUID
    let command: String
    let startedAt: Date
    var directory = ""
    var output: String = ""
    var exitCode: Int32?
    var stopped = false
    var running = true

    init(command: String) {
        self.id = UUID()
        self.command = command
        self.startedAt = Date()
    }

    init(command: String, directory: String) {
        self.id = UUID()
        self.command = command
        self.startedAt = Date()
        self.directory = directory
    }
}

@MainActor
@Observable
final class WorkspaceModel {
    let id = UUID()
    var title = "終端機 1"

    private let connection: any CommandRunner
    var blocks: [Block] = [Block(kind: .containerList)]
    var containers: [String] = []
    var log: [LogEntry] = []
    var isRunning = false
    private(set) var shell: ShellSession?
    var startError: String?
    var pendingConfirmation: String?
    var cwdDisplay: String = "~"

    private var runTask: Task<Void, Never>?

    init(connection: any CommandRunner) {
        self.connection = connection
    }

    var command: String? {
        pipelineDisplay(blocks)
    }

    var canRun: Bool {
        shell != nil
            && !isRunning
            && (pipelineAction(blocks) != nil || pipelineCommand(blocks) != nil)
    }

    var pendingIsDestructive: Bool {
        pendingConfirmation != nil && blocks.first?.kind == .remove
    }

    func start() async {
        do {
            shell = try await ShellSession.start(connection)
            startError = nil
            cwdDisplay = shell?.displayCwd ?? "~"
        } catch {
            shell = nil
            startError = error.localizedDescription
            cwdDisplay = "~"
        }
        await loadContainers()
    }

    func add(_ kind: BlockKind) {
        let block = Block(kind: kind)

        if kind.isSink {
            // 存到檔案：只能放在最後
            if blocks.isEmpty { return }
            if let first = blocks.first, first.kind.isNavigation || first.kind.isWrite || first.kind.isTerminal {
                return
            }
            if blocks.last?.kind.isSink == true {
                blocks[blocks.count - 1] = block
            } else {
                blocks.append(block)
            }
            return
        }

        if kind.isNavigation || kind.isWrite || kind.isTerminal {
            blocks = [block]
            return
        }

        if kind.isSource {
            if let first = blocks.first, first.kind.isNavigation || first.kind.isWrite || first.kind.isTerminal {
                blocks = [block]
            } else if blocks.first?.kind.isSource == true {
                // 只換第一塊，保留後面的過濾
                blocks[0] = block
            } else {
                blocks.insert(block, at: 0)
            }
            return
        }

        // 過濾拼塊
        if let first = blocks.first, first.kind.isNavigation || first.kind.isWrite || first.kind.isTerminal {
            return
        }
        if blocks.last?.kind.isSink == true {
            blocks.insert(block, at: blocks.count - 1)
        } else {
            blocks.append(block)
        }
    }

    func remove(_ id: UUID) {
        blocks.removeAll { $0.id == id }
    }

    func move(_ id: UUID, up: Bool) {
        guard let index = blocks.firstIndex(where: { $0.id == id }) else { return }
        // 【Claude 修正】05b 規格漏寫：存到檔案本身也不能移動（只限制了目標位置）
        if blocks[index].kind.isSink { return }
        let target = up ? index - 1 : index + 1
        guard target >= 1, target < blocks.count else { return }
        if blocks.last?.kind.isSink == true && target >= blocks.count - 1 { return }
        blocks.swapAt(index, target)
    }

    func loadContainers() async {
        do {
            let (out, _, _) = try await connection.runCollecting("docker ps -a --format '{{.Names}}'")
            containers = out.split(separator: "\n").map { String($0) }.filter { !$0.isEmpty }
        } catch {
            containers = []
        }
    }

    func run() {
        guard canRun else { return }

        if let action = pipelineAction(blocks) {
            let display = pipelineDisplay(blocks) ?? ""
            let entry = LogEntry(command: display, directory: cwdDisplay)
            log.append(entry)
            let entryID = entry.id
            isRunning = true
            runTask = Task { [weak self] in
                guard let self else { return }
                await self.executeDirectoryAction(action, entryID: entryID)
            }
            return
        }

        if pipelineIsWrite(blocks) {
            if let cmd = pipelineCommand(blocks) {
                pendingConfirmation = cmd
            }
            return
        }

        guard let cmd = pipelineCommand(blocks) else { return }
        executeShellCommand(cmd, directory: cwdDisplay, terminal: pipelineIsTerminal(blocks))
    }

    func confirmRun() {
        guard let cmd = pendingConfirmation else { return }
        pendingConfirmation = nil
        guard !isRunning else { return }
        executeShellCommand(cmd, directory: cwdDisplay)
    }

    func cancelConfirmation() {
        pendingConfirmation = nil
    }

    func stop() {
        runTask?.cancel()
        runTask = nil
        if let idx = log.lastIndex(where: { $0.running }) {
            log[idx].stopped = true
            log[idx].running = false
        }
        isRunning = false
    }

    func clearLog() {
        log.removeAll()
    }

    private func executeDirectoryAction(_ action: DirectoryAction, entryID: UUID) async {
        guard let shell else {
            setOutput("尚未連線到工作階段\n", exitCode: 1, to: entryID)
            finish(entryID)
            return
        }
        do {
            switch action {
            case .cd(let target):
                let newPath = try await shell.changeDirectory(target)
                setOutput("目前位置：" + shell.display(newPath) + "\n", exitCode: 0, to: entryID)
            case .pushd(let path):
                let stack = try await shell.pushDirectory(path)
                setOutput(stack.map { shell.display($0) }.joined(separator: " ") + "\n", exitCode: 0, to: entryID)
            case .popd:
                let stack = try await shell.popDirectory()
                setOutput(stack.map { shell.display($0) }.joined(separator: " ") + "\n", exitCode: 0, to: entryID)
            // 【Claude 暫時】07a 新增 DirectoryAction 後先讓專案能編譯，07d 拿掉
            default:
                break
            }
        } catch {
            setOutput(error.localizedDescription + "\n", exitCode: 1, to: entryID)
        }
        cwdDisplay = shell.displayCwd
        finish(entryID)
    }

    private func executeShellCommand(_ cmd: String, directory: String, terminal: Bool = false) {
        guard let shell else { return }
        let entry = LogEntry(command: cmd, directory: directory)
        log.append(entry)
        let entryID = entry.id
        isRunning = true

        runTask = Task { [weak self] in
            guard let self else { return }
            do {
                let events = terminal ? shell.runInTerminal(cmd) : shell.run(cmd)
                for try await event in events {
                    if Task.isCancelled { break }
                    switch event {
                    case .stdout(let text), .stderr(let text):
                        self.appendOutput(text, to: entryID)
                    case .exit(let code):
                        self.setExitCode(code, for: entryID)
                    }
                }
            } catch {
                if !Task.isCancelled {
                    self.appendOutput("\n執行失敗：" + error.localizedDescription, to: entryID)
                }
            }
            self.finish(entryID)
        }
    }

    private func setOutput(_ text: String, exitCode: Int32, to id: UUID) {
        guard let idx = log.firstIndex(where: { $0.id == id }) else { return }
        log[idx].output = text
        log[idx].exitCode = exitCode
    }

    private func appendOutput(_ text: String, to id: UUID) {
        guard let idx = log.firstIndex(where: { $0.id == id }) else { return }
        let current = log[idx].output
        if current.count >= 200_000 {
            if !current.hasSuffix("…（輸出過長，已截斷）") {
                log[idx].output = current + "…（輸出過長，已截斷）"
            }
            return
        }
        log[idx].output += text
        if log[idx].output.count > 200_000 {
            log[idx].output = String(log[idx].output.prefix(200_000)) + "…（輸出過長，已截斷）"
        }
    }

    private func setExitCode(_ code: Int32, for id: UUID) {
        guard let idx = log.firstIndex(where: { $0.id == id }) else { return }
        log[idx].exitCode = code
    }

    private func finish(_ id: UUID) {
        guard let idx = log.firstIndex(where: { $0.id == id }) else { return }
        log[idx].running = false
        isRunning = false
        runTask = nil
    }
}
```

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。