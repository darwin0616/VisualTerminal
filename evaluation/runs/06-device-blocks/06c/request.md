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

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。