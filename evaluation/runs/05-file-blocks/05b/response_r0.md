```swift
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
            if let first = blocks.first, first.kind.isNavigation || first.kind.isWrite {
                return
            }
            if blocks.last?.kind.isSink == true {
                blocks[blocks.count - 1] = block
            } else {
                blocks.append(block)
            }
            return
        }

        if kind.isNavigation || kind.isWrite {
            blocks = [block]
            return
        }

        if kind.isSource {
            if let first = blocks.first, first.kind.isNavigation || first.kind.isWrite {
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
        if let first = blocks.first, first.kind.isNavigation || first.kind.isWrite {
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
        executeShellCommand(cmd, directory: cwdDisplay)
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
            }
        } catch {
            setOutput(error.localizedDescription + "\n", exitCode: 1, to: entryID)
        }
        cwdDisplay = shell.displayCwd
        finish(entryID)
    }

    private func executeShellCommand(_ cmd: String, directory: String) {
        guard let shell else { return }
        let entry = LogEntry(command: cmd, directory: directory)
        log.append(entry)
        let entryID = entry.id
        isRunning = true

        runTask = Task { [weak self] in
            guard let self else { return }
            do {
                for try await event in shell.run(cmd) {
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

```swift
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

說明：`WorkspaceModel` 的 `add` 與 `move` 依規格調整，`run()` 改用 `pipelineIsWrite`，並新增 `pendingIsDestructive`。`WorkspaceTabs` 每個分頁持有自己的 `WorkspaceModel`（各自的 ShellSession），共用同一條 `connection`，因此分頁 2 的 `tail -f` 執行中分頁 1 仍可執行。關閉分頁時若正在執行會先 `stop()`，關閉選取分頁時改選同位置（或新的最後一個）分頁。