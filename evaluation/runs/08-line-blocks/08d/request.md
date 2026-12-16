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
    var aliases: [ShellAlias] = []
    var trace = false
    var acceptsInput = false
    private var inputContinuation: AsyncStream<String>.Continuation?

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
            if let first = blocks.first, first.kind.isNavigation || first.kind.isWrite || first.kind.isTerminal || first.kind.isSession {
                return
            }
            if blocks.last?.kind.isSink == true {
                blocks[blocks.count - 1] = block
            } else {
                blocks.append(block)
            }
            return
        }

        if kind.isNavigation || kind.isWrite || kind.isTerminal || kind.isSession {
            blocks = [block]
            return
        }

        if kind.isSource {
            if let first = blocks.first, first.kind.isNavigation || first.kind.isWrite || first.kind.isTerminal || first.kind.isSession {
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
        if let first = blocks.first, first.kind.isNavigation || first.kind.isWrite || first.kind.isTerminal || first.kind.isSession {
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
        executeShellCommand(cmd, directory: cwdDisplay, terminal: pipelineIsTerminal(blocks), input: pipelineAcceptsInput(blocks))
    }

    func confirmRun() {
        guard let cmd = pendingConfirmation else { return }
        pendingConfirmation = nil
        guard !isRunning else { return }
        executeShellCommand(cmd, directory: cwdDisplay, input: pipelineAcceptsInput(blocks))
    }

    func cancelConfirmation() {
        pendingConfirmation = nil
    }

    func stop() {
        endInput()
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
            case .alias(let name, let value):
                let r = try await shell.defineAlias(name, value)
                setOutput(r.stdout + r.stderr, exitCode: r.exitCode ?? 1, to: entryID)
            case .unalias(let name):
                let r = try await shell.removeAlias(name)
                setOutput(r.stdout + r.stderr, exitCode: r.exitCode ?? 1, to: entryID)
            case .trace(let on):
                shell.setTrace(on)
                setOutput(on ? "之後的指令會先顯示展開後的結果（+ 開頭的行）\n" : "不再顯示展開的結果\n", exitCode: 0, to: entryID)
            }
        } catch {
            setOutput(error.localizedDescription + "\n", exitCode: 1, to: entryID)
        }
        cwdDisplay = shell.displayCwd
        aliases = shell.aliases
        trace = shell.trace
        finish(entryID)
    }

    private func executeShellCommand(_ cmd: String, directory: String, terminal: Bool = false, input: Bool = false) {
        guard let shell else { return }
        let entry = LogEntry(command: cmd, directory: directory)
        log.append(entry)
        let entryID = entry.id
        isRunning = true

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

        runTask = Task { [weak self] in
            guard let self else { return }
            do {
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
        endInput()
        guard let idx = log.firstIndex(where: { $0.id == id }) else { return }
        log[idx].running = false
        isRunning = false
        runTask = nil
    }
}
```

```swift
// File: WorkspaceTabs.swift
// File: WorkspaceTabs.swift
import Foundation
import VisualTerminalCore

/// 工作區的終端機分頁。每個分頁是一個 WorkspaceModel：有自己的工作階段（目前位置）、拼塊與紀錄；
/// 所有分頁共用同一條連線，可以同時執行（例如分頁 2 的 tail -f 執行中，分頁 1 照常執行）。
@MainActor
@Observable
final class WorkspaceTabs {
    private(set) var tabs: [WorkspaceModel]
    var selectedID: UUID
    private let connection: any CommandRunner
    private var nextNumber = 2

    var selected: WorkspaceModel {
        tabs.first { $0.id == selectedID } ?? tabs[0]
    }

    var anyRunning: Bool {
        tabs.contains { $0.isRunning }
    }

    init(connection: any CommandRunner) {
        self.connection = connection
        let first = WorkspaceModel(connection: connection)
        first.title = "終端機 1"
        self.tabs = [first]
        self.selectedID = first.id
    }

    func startFirst() async {
        await tabs[0].start()
    }

    @discardableResult
    func addTab() async -> WorkspaceModel {
        let number = nextNumber
        nextNumber += 1
        let tab = WorkspaceModel(connection: connection)
        tab.title = "終端機 \(number)"
        tabs.append(tab)
        selectedID = tab.id
        await tab.start()
        return tab
    }

    func close(_ id: UUID) {
        guard tabs.count > 1 else { return }
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        let tab = tabs[index]
        if tab.isRunning {
            tab.stop()
        }
        let wasSelected = (selectedID == id)
        tabs.remove(at: index)
        if wasSelected {
            let newIndex = min(index, tabs.count - 1)
            selectedID = tabs[newIndex].id
        }
    }

    func select(_ id: UUID) {
        guard tabs.contains(where: { $0.id == id }) else { return }
        selectedID = id
    }
}
```

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。