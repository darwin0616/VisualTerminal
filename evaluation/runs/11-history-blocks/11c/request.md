請讓 VisualTerminal 的工作區記住執行過的指令，並能重複執行（第 16 章）。**只修改 `WorkspaceModel.swift`**，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

已經有：
- `CommandHistory<Item>`（核心）：`init(limit: Int = 1000)`、`mutating func add(_ command: String, item: Item)`、`func find(_ event: HistoryEvent) -> Entry?`（`Entry` 有 `number`、`command`、`item`）、`func listing(_ count: Int? = nil) -> String`、`var limit: Int`。
- `Block.copied() -> Block`：內容相同、id 不同。
- `BlockKind.isAlone: Bool`：整個拼塊區只能有這一塊。
- `DirectoryAction.history(Int?)`、`DirectoryAction.again(HistoryEvent)`。

## 1. LogEntry
在 `var prompt: String? …` 的下一行新增：
```swift
var blocks: [Block] = []   // 執行當時的拼塊，可以放回拼塊區
```

## 2. 歷史紀錄
1. 在 `var nounset = false` 的下一行新增：
```swift
private(set) var history = CommandHistory<[Block]>()
```
2. 新增一個方法（放在 `loadPrompt` 的前面）：
```swift
/// 記住執行的指令與當時的拼塊（歷史紀錄、放回拼塊）。要在執行之前呼叫，history 才會列出自己
private func remember(_ command: String, entryID: UUID) {
    history.add(command, item: blocks)
    if let idx = log.firstIndex(where: { $0.id == entryID }) {
        log[idx].blocks = blocks
    }
}
```
3. 在原本呼叫 `loadPrompt(for: entryID)` 的 3 個地方，緊接在它的下一行呼叫 `remember`，指令是那一筆紀錄的文字：`run()` 裡是 `display`、`executeShellCommand` 是 `cmd`、`executeInBackground` 是 `display`。
4. `executeShellCommand` 結束時更新 `self.variables = shell.variables` 的下一行，更新保留的數量（`HISTSIZE` 變數；沒有設定或不是數字時是 1000，負數代表不限制）：
```swift
let size = self.variables.first { $0.name == "HISTSIZE" }.flatMap { Int($0.value) } ?? 1000
self.history.limit = size < 0 ? Int.max : size
```

## 3. 重複執行
1. `run()` 最前面的 `guard canRun else { return }` 之後、原本的 `if let action = …` 之前加：
```swift
if case .again(let event)? = pipelineAction(blocks) {
    repeatCommand(event)
    return
}
```
2. 新增方法（放在 `run()` 的後面）：
```swift
/// 重複執行舊的指令：把當時的拼塊放回拼塊區再執行，所以寫入與刪除一樣會先確認
private func repeatCommand(_ event: HistoryEvent) {
    guard let found = history.find(event) else {
        var entry = LogEntry(command: event.description, directory: cwdDisplay)
        entry.output = "\(event)：找不到符合的指令（event not found）\n"
        entry.exitCode = 1
        entry.running = false
        log.append(entry)
        return
    }
    blocks = found.item.map { $0.copied() }
    run()
}

/// 把某一筆紀錄當時的拼塊放回拼塊區（不執行）
func reuse(_ id: UUID) {
    guard let entry = log.first(where: { $0.id == id }), !entry.blocks.isEmpty else { return }
    blocks = entry.blocks.map { $0.copied() }
}
```
3. `executeDirectoryAction` 的 `switch action` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」），把註解和 `default` 整段拿掉，換成：
   - `case .history(let count):` 呼叫 `setOutput(history.listing(count), exitCode: 0, to: entryID)`。
   - `case .again:` 只寫 `break`（已經在 `run()` 處理）。

## 4. 加入拼塊的規則（`add(_:)`）
`add(_:)` 裡有 4 個條件列出 `isTerminal`、`.traceExpansion`、`.unboundCheck`、`.directoryStack`，把每一個條件裡的**這 4 項**換成一個 `isAlone`，條件裡的其他項目（`.alias`、`.variable`、`.childShell`）保留：
1. `kind.isConnector` 裡：`if blocks.contains(where: { $0.kind.isAlone }) { return }`
2. `kind == .background` 裡：`$0.kind.isAlone || $0.kind == .alias || $0.kind == .variable || $0.kind == .childShell`
3. `if !before.isEmpty && kind.isAlone {`
4. `if kind.isAlone || kind == .alias || kind == .variable || kind == .childShell {`

請輸出完整的 `WorkspaceModel.swift`，前一行寫 `// File: WorkspaceModel.swift`（檔案內容裡不要再重複這一行）。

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
    var prompt: String?      // 設定過 PS1 時的提示字元；nil 時顯示「目錄 $」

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
    var nounset = false
    var variables: [ShellVariable] = []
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
            if blocks.contains(where: { $0.kind.isTerminal || $0.kind == .traceExpansion || $0.kind == .unboundCheck || $0.kind == .directoryStack }) { return }
            // 【Claude 修正】10d 沒有限定「內嵌」，連 ; && || 也不能接在子 shell 後面
            if kind == .embed, blocks.contains(where: { $0.kind == .childShell }) { return }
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
            if blocks.contains(where: { $0.kind.isTerminal || $0.kind == .traceExpansion || $0.kind == .unboundCheck || $0.kind == .directoryStack || $0.kind == .alias || $0.kind == .variable || $0.kind == .childShell }) { return }
            blocks.append(block)
            return
        }

        let range = activeSegmentRange(blocks)
        let before = Array(blocks[..<range.lowerBound])
        let after = Array(blocks[range.upperBound...])

        if before.last?.kind == .embed {
            if kind.acceptsEmbedded || kind.category == .filter || kind.isSink {
                // 允許加入
            } else {
                return
            }
        }

        if !before.isEmpty && (kind.isTerminal || kind == .traceExpansion || kind == .unboundCheck || kind == .directoryStack) {
            return
        }
        if kind.isTerminal || kind == .traceExpansion || kind == .unboundCheck || kind == .directoryStack || kind == .alias || kind == .variable || kind == .childShell {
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
            loadPrompt(for: entryID)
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
            executeShellCommand(runCommand, directory: cwdDisplay, terminal: pipelineIsTerminal(blocks), line: pipelineIsLine(blocks), input: pipelineAcceptsInput(blocks), variables: pipelineVariableNames(blocks))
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
            case .nounset(let on):
                shell.setNounset(on)
                setOutput(on ? "之後使用不存在的變數時會顯示錯誤（unbound variable）\n" : "不存在的變數會代入空白\n", exitCode: 0, to: entryID)
            // 【Claude 暫時】11a 新增 DirectoryAction 後先讓專案能編譯，11c 拿掉
            default:
                break
            }
        } catch {
            setOutput(error.localizedDescription + "\n", exitCode: 1, to: entryID)
        }
        cwdDisplay = shell.displayCwd
        aliases = shell.aliases
        trace = shell.trace
        nounset = shell.nounset
        finish(entryID)
    }

    private func executeShellCommand(_ cmd: String, directory: String, terminal: Bool = false, line: Bool = false, input: Bool = false, variables names: [String] = []) {
        guard let shell else { return }
        let entry = LogEntry(command: cmd, directory: directory)
        log.append(entry)
        let entryID = entry.id
        loadPrompt(for: entryID)
        isRunning = true

        let events: AsyncThrowingStream<SSHOutput, Error>
        if line || !names.isEmpty {
            if input {
                let (stream, continuation) = AsyncStream.makeStream(of: String.self)
                inputContinuation = continuation
                acceptsInput = true
                events = shell.runLine(cmd, input: stream, variables: names)
            } else {
                events = shell.runLine(cmd, variables: names)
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
                self.variables = shell.variables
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
        loadPrompt(for: entryID)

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

    /// 設定過 PS1 時，取得這一筆紀錄的提示字元。要在執行指令之前呼叫（用執行前的位置）
    private func loadPrompt(for id: UUID) {
        guard let request = shell?.promptRequest() else { return }
        Task { [weak self] in
            guard let text = await request() else { return }
            guard let self, let idx = self.log.firstIndex(where: { $0.id == id }) else { return }
            self.log[idx].prompt = text
        }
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