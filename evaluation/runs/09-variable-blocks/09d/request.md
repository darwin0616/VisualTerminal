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
    var background = false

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
    private var backgroundTasks: [UUID: Task<Void, Never>] = [:]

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
        pendingConfirmation != nil && pipelineIsDestructive(blocks)
    }

    var hasBackground: Bool {
        log.contains { $0.running && $0.background }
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

        if kind.isConnector {
            if blocks.isEmpty { return }
            if blocks.last?.kind == .background { return }
            if blocks.contains(where: { $0.kind.isTerminal || $0.kind == .traceExpansion || $0.kind == .directoryStack }) { return }
            if blocks.last?.kind.isConnector == true {
                blocks[blocks.count - 1] = block
            } else {
                blocks.append(block)
            }
            return
        }

        if kind == .background {
            if blocks.isEmpty { return }
            if blocks.last?.kind.isConnector == true || blocks.last?.kind == .background { return }
            if blocks.contains(where: { $0.kind.isTerminal || $0.kind == .traceExpansion || $0.kind == .directoryStack || $0.kind == .alias }) { return }
            blocks.append(block)
            return
        }

        let range = activeSegmentRange(blocks)
        let before = Array(blocks[..<range.lowerBound])
        let after = Array(blocks[range.upperBound...])

        if !before.isEmpty && (kind.isTerminal || kind == .traceExpansion || kind == .directoryStack) {
            return
        }
        if kind.isTerminal || kind == .traceExpansion || kind == .directoryStack || kind == .alias {
            let newAfter: [Block] = []
            blocks = before + adding(block, to: Array(blocks[range])) + newAfter
            return
        }
        blocks = before + adding(block, to: Array(blocks[range])) + after
    }

    /// 把一塊加進一段（一條管線）裡，回傳新的一段
    private func adding(_ block: Block, to segment: [Block]) -> [Block] {
        let kind = block.kind

        if kind.isSink {
            // 存到檔案：只能放在最後
            if segment.isEmpty { return segment }
            if let first = segment.first, first.kind.isNavigation || first.kind.isWrite || first.kind.isTerminal || first.kind.isSession {
                return segment
            }
            if segment.last?.kind.isSink == true {
                var newSegment = segment
                newSegment[newSegment.count - 1] = block
                return newSegment
            } else {
                var newSegment = segment
                newSegment.append(block)
                return newSegment
            }
        }

        if kind.isNavigation || kind.isWrite || kind.isTerminal || kind.isSession {
            return [block]
        }

        if kind.isSource {
            if let first = segment.first, first.kind.isNavigation || first.kind.isWrite || first.kind.isTerminal || first.kind.isSession {
                return [block]
            } else if segment.first?.kind.isSource == true {
                // 只換第一塊，保留後面的過濾
                var newSegment = segment
                newSegment[0] = block
                return newSegment
            } else {
                var newSegment = segment
                newSegment.insert(block, at: 0)
                return newSegment
            }
        }

        // 過濾拼塊
        if let first = segment.first, first.kind.isNavigation || first.kind.isWrite || first.kind.isTerminal || first.kind.isSession {
            return segment
        }
        if segment.last?.kind.isSink == true {
            var newSegment = segment
            newSegment.insert(block, at: newSegment.count - 1)
            return newSegment
        } else {
            var newSegment = segment
            newSegment.append(block)
            return newSegment
        }
    }

    func remove(_ id: UUID) {
        blocks.removeAll { $0.id == id }
        blocks = pipelineNormalized(blocks)
    }

    /// 這一塊能不能往上／往下移：只有過濾拼塊可以，而且只能在自己的那一段裡，不能移到第一塊（資料來源）或存到檔案的位置
    func canMove(_ id: UUID, up: Bool) -> Bool {
        guard let index = blocks.firstIndex(where: { $0.id == id }) else { return false }
        guard blocks[index].kind.category == .filter else { return false }
        let target = up ? index - 1 : index + 1
        guard target >= 0, target < blocks.count else { return false }
        guard blocks[target].kind.category == .filter else { return false }
        return true
    }

    func move(_ id: UUID, up: Bool) {
        guard canMove(id, up: up) else { return }
        guard let index = blocks.firstIndex(where: { $0.id == id }) else { return }
        let target = up ? index - 1 : index + 1
        blocks.swapAt(index, target)
    }

    func clearBlocks() {
        blocks = []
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

        execute()
    }

    func confirmRun() {
        guard let _ = pendingConfirmation else { return }
        pendingConfirmation = nil
        guard !isRunning else { return }
        execute()
    }

    private func execute() {
        guard let runCommand = pipelineRunCommand(blocks), let display = pipelineCommand(blocks) else { return }
        if pipelineRunsInBackground(blocks) {
            executeInBackground(runCommand, display: display)
        } else {
            executeShellCommand(runCommand, directory: cwdDisplay, terminal: pipelineIsTerminal(blocks), line: pipelineIsLine(blocks), input: pipelineAcceptsInput(blocks))
        }
    }

    func cancelConfirmation() {
        pendingConfirmation = nil
    }

    func stop() {
        endInput()
        runTask?.cancel()
        runTask = nil
        if let idx = log.lastIndex(where: { $0.running && !$0.background }) {
            log[idx].stopped = true
            log[idx].running = false
        }
        isRunning = false
    }

    func stopBackground(_ id: UUID) {
        guard let idx = log.firstIndex(where: { $0.id == id }) else { return }
        guard log[idx].running, log[idx].background else { return }
        backgroundTasks[id]?.cancel()
        backgroundTasks.removeValue(forKey: id)
        log[idx].stopped = true
        log[idx].running = false
    }

    /// 全部停止（關閉分頁、中斷連線時）：執行中的指令與所有背景的指令
    func stopAll() {
        if isRunning {
            stop()
        }
        for entry in log where entry.running && entry.background {
            stopBackground(entry.id)
        }
    }

    func clearLog() {
        log.removeAll { !$0.running }
    }

    /// 把一行回答送給執行中的指令（後面自動加換行），並記在輸出紀錄（和終端機一樣會顯示打的字）
    func sendInput(_ text: String) {
        guard acceptsInput, let continuation = inputContinuation else { return }
        continuation.yield(text + "\n")
        if let idx = log.lastIndex(where: { $0.running && !$0.background }) {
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

    private func executeShellCommand(_ cmd: String, directory: String, terminal: Bool = false, line: Bool = false, input: Bool = false) {
        guard let shell else { return }
        let entry = LogEntry(command: cmd, directory: directory)
        log.append(entry)
        let entryID = entry.id
        isRunning = true

        let events: AsyncThrowingStream<SSHOutput, Error>
        if line {
            if input {
                let (stream, continuation) = AsyncStream.makeStream(of: String.self)
                inputContinuation = continuation
                acceptsInput = true
                events = shell.runLine(cmd, input: stream)
            } else {
                events = shell.runLine(cmd)
            }
        } else if terminal {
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
            await self.consume(events, entryID: entryID)
            if !Task.isCancelled, let shell = self.shell {
                self.cwdDisplay = shell.displayCwd
            }
            self.finish(entryID)
        }
    }

    /// 在背景執行：不影響 isRunning，可以馬上執行別的指令
    private func executeInBackground(_ cmd: String, display: String) {
        guard let shell else { return }
        var entry = LogEntry(command: display, directory: cwdDisplay)
        entry.background = true
        log.append(entry)
        let entryID = entry.id

        let events = shell.run(cmd)
        backgroundTasks[entryID] = Task { [weak self] in
            guard let self else { return }
            await self.consume(events, entryID: entryID)
            if let idx = self.log.firstIndex(where: { $0.id == entryID }) {
                self.log[idx].running = false
            }
            self.backgroundTasks.removeValue(forKey: entryID)
        }
    }

    private func consume(_ events: AsyncThrowingStream<SSHOutput, Error>, entryID: UUID) async {
        do {
            for try await event in events {
                if Task.isCancelled { break }
                switch event {
                case .stdout(let text), .stderr(let text):
                    appendOutput(text, to: entryID)
                case .exit(let code):
                    setExitCode(code, for: entryID)
                }
            }
        } catch {
            if !Task.isCancelled {
                appendOutput("\n執行失敗：" + error.localizedDescription, to: entryID)
            }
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
        guard log[idx].running else { return }
        endInput()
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