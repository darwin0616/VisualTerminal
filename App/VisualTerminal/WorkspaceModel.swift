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
    var blocks: [Block] = []   // 執行當時的拼塊，可以放回拼塊區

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
    private(set) var pendingDetails: String?   // 確認畫面要顯示的「符合的檔案」
    private(set) var isPreparing = false       // 正在查詢符合的檔案，還沒跳出確認
    var cwdDisplay: String = "~"
    var aliases: [ShellAlias] = []
    var trace = false
    var nounset = false
    var noclobber = false
    private(set) var history = CommandHistory<[Block]>()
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
            && !isPreparing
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
            if blocks.contains(where: { $0.kind.isAlone }) { return }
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
            if blocks.contains(where: { $0.kind.isAlone || $0.kind == .alias || $0.kind == .variable || $0.kind == .childShell }) { return }
            blocks.append(block)
            return
        }

        // 錯誤訊息：接在目前這一段最後一個指令後面（存到檔案的前面）；那裡已經有一塊時換掉
        if kind == .errorOutput {
            let active = activeSegmentRange(blocks)
            var index = active.upperBound
            if index > active.lowerBound, blocks[index - 1].kind.isSink { index -= 1 }
            guard index > active.lowerBound else { return }
            if blocks[index - 1].kind == .errorOutput {
                blocks[index - 1] = block
            } else if blocks[index - 1].kind.acceptsErrorOutput {
                blocks.insert(block, at: index)
            }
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

        if !before.isEmpty && kind.isAlone {
            return
        }
        if kind.isAlone || kind == .alias || kind == .variable || kind == .childShell {
            let newAfter: [Block] = []
            blocks = before + adding(block, to: Array(blocks[range])) + newAfter
            return
        }
        // 換掉的資料來源不能接「錯誤訊息」時，把它一起拿掉
        blocks = pipelineNormalized(before + adding(block, to: Array(blocks[range])) + after)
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

        if case .again(let event)? = pipelineAction(blocks) {
            repeatCommand(event)
            return
        }

        if let action = pipelineAction(blocks) {
            let display = pipelineDisplay(blocks) ?? ""
            let entry = LogEntry(command: display, directory: cwdDisplay)
            log.append(entry)
            let entryID = entry.id
            loadPrompt(for: entryID)
            remember(display, entryID: entryID)
            isRunning = true
            runTask = Task { [weak self] in
                guard let self else { return }
                await self.executeDirectoryAction(action, entryID: entryID)
            }
            return
        }

        if pipelineIsWrite(blocks) {
            if let cmd = pipelineCommand(blocks) {
                askConfirmation(cmd)
            }
            return
        }

        execute()
    }

    /// 執行前先確認。路徑有萬用字元時，先問伺服器符合哪些檔案，再跳出確認
    private func askConfirmation(_ cmd: String) {
        pendingDetails = nil
        guard pipelineNeedsMatches(blocks) else {
            pendingConfirmation = cmd
            return
        }
        let paths = pipelineMatchPaths(blocks)
        let listCommand = pipelineFindListCommand(blocks)
        guard let shell, paths != nil || listCommand != nil else {
            pendingDetails = "這一行有多個指令，無法先列出符合的檔案。"
            pendingConfirmation = cmd
            return
        }
        let asked = blocks
        isPreparing = true
        Task { [weak self] in
            var details: String
            do {
                if let listCommand {
                    details = matchedFilesSummary(try await shell.found(listCommand))
                } else {
                    details = matchedFilesSummary(try await shell.matches(paths ?? []))
                }
            } catch {
                details = "無法列出符合的檔案：" + error.localizedDescription
            }
            guard let self else { return }
            self.isPreparing = false
            guard self.blocks == asked else { return }   // 查詢時拼塊被改掉了：不確認舊的指令
            self.pendingDetails = details
            self.pendingConfirmation = cmd
        }
    }

    /// 重複執行舊的指令：把當時的拼塊放回拼塊區再執行，所以寫入與刪除一樣會先確認
    private func repeatCommand(_ event: HistoryEvent) {
        guard let found = history.find(event) else {
            logFailure(event.description, "\(event)：找不到符合的指令（event not found）")
            return
        }
        if case .substitute(_, let old, let new) = event {
            guard let target = event.applying(to: found.command) else {
                logFailure(event.description, "\(event)：「\(found.command)」裡沒有「\(old)」（substitution failed）")
                return
            }
            guard let changed = blocksSubstituting(found.item, old, new), pipelineDisplay(changed) == target else {
                logFailure(event.description, "\(event)：無法在拼塊裡套用這個取代，結果應該是「\(target)」")
                return
            }
            blocks = changed
            run()
            return
        }
        blocks = found.item.map { $0.copied() }
        run()
    }

    private func logFailure(_ command: String, _ message: String) {
        var entry = LogEntry(command: command, directory: cwdDisplay)
        entry.output = message + "\n"
        entry.exitCode = 1
        entry.running = false
        log.append(entry)
    }

    /// 把某一筆紀錄當時的拼塊放回拼塊區（不執行）
    func reuse(_ id: UUID) {
        guard let entry = log.first(where: { $0.id == id }), !entry.blocks.isEmpty else { return }
        blocks = entry.blocks.map { $0.copied() }
    }

    func confirmRun() {
        guard let _ = pendingConfirmation else { return }
        pendingConfirmation = nil
        pendingDetails = nil
        guard !isRunning else { return }
        execute()
    }

    private func execute() {
        guard let runCommand = pipelineRunCommand(blocks), let display = pipelineCommand(blocks) else { return }
        if pipelineRunsInBackground(blocks) {
            executeInBackground(runCommand, display: display)
        } else {
            executeShellCommand(runCommand, directory: cwdDisplay, terminal: pipelineIsTerminal(blocks), line: pipelineIsLine(blocks), input: pipelineAcceptsInput(blocks), variables: pipelineVariableNames(blocks), sourcing: pipelineSources(blocks))
        }
    }

    func cancelConfirmation() {
        pendingConfirmation = nil
        pendingDetails = nil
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
            case .noclobber(let on):
                shell.setNoclobber(on)
                setOutput(on ? "之後存到已經存在的檔案時會顯示錯誤，不會覆蓋\n" : "存到已經存在的檔案時會直接覆蓋\n", exitCode: 0, to: entryID)
            case .history(let count):
                setOutput(history.listing(count), exitCode: 0, to: entryID)
            case .again:
                break
            }
        } catch {
            setOutput(error.localizedDescription + "\n", exitCode: 1, to: entryID)
        }
        cwdDisplay = shell.displayCwd
        aliases = shell.aliases
        trace = shell.trace
        nounset = shell.nounset
        noclobber = shell.noclobber
        finish(entryID)
    }

    private func executeShellCommand(_ cmd: String, directory: String, terminal: Bool = false, line: Bool = false, input: Bool = false, variables names: [String] = [], sourcing: Bool = false) {
        guard let shell else { return }
        let entry = LogEntry(command: cmd, directory: directory)
        log.append(entry)
        let entryID = entry.id
        loadPrompt(for: entryID)
        remember(cmd, entryID: entryID)
        isRunning = true

        let events: AsyncThrowingStream<SSHOutput, Error>
        if line || !names.isEmpty || sourcing {
            if input {
                let (stream, continuation) = AsyncStream.makeStream(of: String.self)
                inputContinuation = continuation
                acceptsInput = true
                events = shell.runLine(cmd, input: stream, variables: names, sourcing: sourcing)
            } else {
                events = shell.runLine(cmd, variables: names, sourcing: sourcing)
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
                let size = self.variables.first { $0.name == "HISTSIZE" }.flatMap { Int($0.value) } ?? 1000
                self.history.limit = size < 0 ? Int.max : size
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
        remember(display, entryID: entryID)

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

    /// 記住執行的指令與當時的拼塊（歷史紀錄、放回拼塊）。要在執行之前呼叫，history 才會列出自己
    private func remember(_ command: String, entryID: UUID) {
        history.add(command, item: blocks)
        if let idx = log.firstIndex(where: { $0.id == entryID }) {
            log[idx].blocks = blocks
        }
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
