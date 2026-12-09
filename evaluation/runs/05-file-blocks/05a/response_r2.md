錯誤原因：`trimmingWhitespace()` 不存在（改用 `trimmingCharacters(in: .whitespaces)`）、`CharacterSet.contains` 需要 `Unicode.Scalar`（改用 `Set<Character>`）、`category` 的三元運算式寫錯、以及 `WorkspaceModel` 需要 `DirectoryAction` 型別（在 `Blocks.swift` 中補上並讓 `directoryAction`/`pipelineAction` 回傳它）。

```swift
// File: Blocks.swift
import Foundation
import VisualTerminalCore

enum BlockCategory: String, CaseIterable, Sendable {
    case source, filter, output, file, directory, help

    var title: String {
        switch self {
        case .source: return "資料來源"
        case .filter: return "過濾與處理"
        case .output: return "輸出"
        case .file: return "檔案"
        case .directory: return "目錄"
        case .help: return "說明"
        }
    }
}

enum BlockKind: String, CaseIterable, Sendable {
    case containerList, containerLogs, readFile, search, replace, head, tail, sort, countLines, unique,
         currentDirectory, listDirectory, changeDirectory, directoryStack, makeDirectory, removeDirectory, manual,
         text, saveToFile, fileType, download, touchFile, copy, move, remove, rename

    var title: String {
        switch self {
        case .containerList: return "列出容器"
        case .containerLogs: return "容器日誌"
        case .readFile: return "讀取檔案"
        case .search: return "搜尋文字"
        case .replace: return "取代文字"
        case .head: return "前幾行"
        case .tail: return "後幾行"
        case .sort: return "排序"
        case .countLines: return "行數統計"
        case .unique: return "去除重複"
        case .currentDirectory: return "目前目錄"
        case .listDirectory: return "列出目錄"
        case .changeDirectory: return "切換目錄"
        case .directoryStack: return "目錄堆疊"
        case .makeDirectory: return "建立目錄"
        case .removeDirectory: return "刪除目錄"
        case .manual: return "說明文件"
        case .text: return "輸入文字"
        case .saveToFile: return "存到檔案"
        case .fileType: return "檔案類型"
        case .download: return "下載"
        case .touchFile: return "建立空檔／更新時間"
        case .copy: return "複製"
        case .move: return "搬移／改名"
        case .remove: return "刪除"
        case .rename: return "批次改名"
        }
    }

    var symbol: String {
        switch self {
        case .containerList: return "shippingbox"
        case .containerLogs: return "doc.text"
        case .readFile: return "doc.text.magnifyingglass"
        case .search: return "magnifyingglass"
        case .replace: return "text.badge.checkmark"
        case .head: return "arrow.up.to.line"
        case .tail: return "arrow.down.to.line"
        case .sort: return "arrow.up.arrow.down"
        case .countLines: return "number"
        case .unique: return "list.bullet.rectangle"
        case .currentDirectory: return "folder"
        case .listDirectory: return "folder.fill"
        case .changeDirectory: return "arrow.right.circle"
        case .directoryStack: return "rectangle.stack"
        case .makeDirectory: return "folder.badge.plus"
        case .removeDirectory: return "folder.badge.minus"
        case .manual: return "book"
        case .text: return "character.cursor.ibeam"
        case .saveToFile: return "square.and.arrow.down"
        case .fileType: return "doc.questionmark"
        case .download: return "arrow.down.circle"
        case .touchFile: return "doc.badge.plus"
        case .copy: return "doc.on.doc"
        case .move: return "arrow.right.doc.on.clipboard"
        case .remove: return "trash"
        case .rename: return "pencil.and.list.clipboard"
        }
    }

    var summary: String {
        switch self {
        case .containerList: return "列出正在執行的容器"
        case .containerLogs: return "讀取容器的日誌"
        case .readFile: return "讀取檔案內容"
        case .search: return "搜尋含有特定文字的行"
        case .replace: return "把文字換成另一段"
        case .head: return "只保留前幾行"
        case .tail: return "只保留後幾行"
        case .sort: return "依文字排序"
        case .countLines: return "統計行數"
        case .unique: return "去除連續重複的行"
        case .currentDirectory: return "顯示目前所在的完整路徑"
        case .listDirectory: return "列出目錄內容"
        case .changeDirectory: return "切換到指定目錄"
        case .directoryStack: return "記住目前位置並切換，或回到上一個"
        case .makeDirectory: return "建立目錄"
        case .removeDirectory: return "刪除空目錄"
        case .manual: return "查詢指令的說明文件"
        case .text: return "自己輸入一行或多行文字"
        case .saveToFile: return "把前面的結果存成檔案（覆蓋或附加）"
        case .fileType: return "判斷檔案的真正類型（不看副檔名）"
        case .download: return "從網址下載檔案到目前位置"
        case .touchFile: return "建立空檔案，或修改檔案的時間"
        case .copy: return "複製檔案或目錄"
        case .move: return "搬移或改名檔案"
        case .remove: return "刪除檔案或目錄（無法復原）"
        case .rename: return "把多個檔名中的文字換掉"
        }
    }

    var category: BlockCategory {
        switch self {
        case .search, .replace, .head, .tail, .sort, .countLines, .unique:
            return .filter
        case .saveToFile:
            return .output
        case .fileType, .download, .touchFile, .copy, .move, .remove, .rename:
            return .file
        case .changeDirectory, .directoryStack, .makeDirectory, .removeDirectory:
            return .directory
        case .manual:
            return .help
        default:
            return .source
        }
    }

    var isSource: Bool {
        switch self {
        case .containerList, .containerLogs, .readFile, .currentDirectory, .listDirectory, .manual,
             .text, .fileType, .download, .touchFile, .copy, .move, .remove, .rename:
            return true
        default:
            return false
        }
    }

    var isWrite: Bool {
        switch self {
        case .makeDirectory, .removeDirectory, .saveToFile, .download, .touchFile, .copy, .move, .remove, .rename:
            return true
        default:
            return false
        }
    }

    var isNavigation: Bool {
        switch self {
        case .changeDirectory, .directoryStack, .makeDirectory, .removeDirectory:
            return true
        default:
            return false
        }
    }

    var isSink: Bool { self == .saveToFile }
}

enum ReadMode: String, CaseIterable, Identifiable, Sendable {
    case all, reverse, head, tail, follow, strings, pager

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部內容（cat）"
        case .reverse: return "倒過來（tac）"
        case .head: return "前幾行（head）"
        case .tail: return "後幾行（tail）"
        case .follow: return "持續追蹤（tail -f）"
        case .strings: return "可讀字串（strings）"
        case .pager: return "分頁（more）"
        }
    }
}

enum ListSort: String, CaseIterable, Identifiable, Sendable {
    case name, size, time

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name: return "名稱"
        case .size: return "大小"
        case .time: return "修改時間"
        }
    }
}

enum ContainerColumn: String, CaseIterable, Identifiable, Sendable {
    case name, image, status

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name: return "名稱"
        case .image: return "映像"
        case .status: return "狀態"
        }
    }

    var format: String {
        switch self {
        case .name: return "Names"
        case .image: return "Image"
        case .status: return "Status"
        }
    }
}

enum DirectoryTargetKind: String, CaseIterable, Identifiable, Sendable {
    case home, root, path

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "家目錄"
        case .root: return "根目錄"
        case .path: return "自訂路徑"
        }
    }
}

enum StackAction: String, CaseIterable, Identifiable, Sendable {
    case push, pop

    var id: String { rawValue }

    var title: String {
        switch self {
        case .push: return "記住並切換（pushd）"
        case .pop: return "回到上一個（popd）"
        }
    }
}

enum ManualMode: String, CaseIterable, Identifiable, Sendable {
    case full, short

    var id: String { rawValue }

    var title: String {
        switch self {
        case .full: return "完整說明"
        case .short: return "簡短說明"
        }
    }
}

enum DirectoryAction: Sendable {
    case cd(String)
    case pushd(String)
    case popd
}

struct Block: Identifiable, Sendable {
    var id = UUID()
    var kind: BlockKind
    var text = ""
    var replacement = ""
    var count = 10
    var reverse = false
    var numeric = false
    var showAll = false
    var longFormat = false
    var humanSizes = false
    var container = ""
    var columns: [ContainerColumn] = [.name]
    var path = ""
    var paths: [String] = [""]
    var target: DirectoryTargetKind = .home
    var stackAction: StackAction = .push
    var createParents = false
    var topic = ""
    var manualMode: ManualMode = .full
    var section = 0
    var ignoreCase = false
    var invert = false
    var useRegex = false
    var readMode: ReadMode = .all
    var listSort: ListSort = .name
    var append = false
    var url = ""
    var setTime = false
    var time: Date = Date().addingTimeInterval(-86_400)
    var recursive = false
    var force = false
    var onlyAtEnd = true

    init(kind: BlockKind) {
        self.kind = kind
        if kind == .containerLogs { count = 100 }
    }

    private func cleanedPaths() -> [String] {
        paths.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    private func trimmedText() -> String {
        var t = text
        while t.hasSuffix("\n") { t.removeLast() }
        return t
    }

    var heredocTrailer: String? {
        guard kind == .text else { return nil }
        let t = trimmedText()
        guard t.contains("\n") else { return nil }
        return ShellQuote.heredoc(t).trailer
    }

    var command: String? {
        switch kind {
        case .containerList:
            let cols = columns.isEmpty ? [ContainerColumn.name] : columns
            let fmt = cols.map { $0.format }.joined(separator: " ")
            return "docker ps --format '{{.\(fmt)}}'"
        case .containerLogs:
            let c = container.trimmingCharacters(in: .whitespaces)
            guard !c.isEmpty else { return nil }
            return "docker logs --tail \(count) " + ShellQuote.quote(c)
        case .readFile:
            let ps = cleanedPaths()
            guard !ps.isEmpty else { return nil }
            let name: String
            switch readMode {
            case .all: name = "cat"
            case .reverse: name = "tac"
            case .head:
                guard count >= 1 else { return nil }
                name = "head -n \(count)"
            case .tail:
                guard count >= 1 else { return nil }
                name = "tail -n \(count)"
            case .follow: name = "tail -f"
            case .strings: name = "strings"
            case .pager: name = "more"
            }
            let needsDashDash = ps.contains { $0.hasPrefix("-") }
            let quoted = ps.map { ShellQuote.glob($0) }.joined(separator: " ")
            return needsDashDash ? "\(name) -- \(quoted)" : "\(name) \(quoted)"
        case .search:
            let t = text.trimmingCharacters(in: .whitespaces)
            guard !t.isEmpty else { return nil }
            var parts = ["grep"]
            if ignoreCase { parts.append("-i") }
            parts.append(useRegex ? "-E" : "-F")
            if invert { parts.append("-v") }
            parts.append("--")
            parts.append(ShellQuote.quote(t))
            return parts.joined(separator: " ")
        case .replace:
            guard !text.isEmpty else { return nil }
            return "sed " + ShellQuote.quote("s/\(text)/\(replacement)/g")
        case .head:
            guard count >= 1 else { return nil }
            return "head -n \(count)"
        case .tail:
            guard count >= 1 else { return nil }
            return "tail -n \(count)"
        case .sort:
            var cmd = "sort"
            if reverse { cmd += " -r" }
            if numeric { cmd += " -n" }
            return cmd
        case .countLines:
            return "wc -l"
        case .unique:
            return "uniq"
        case .currentDirectory:
            return "pwd"
        case .listDirectory:
            var opts = ""
            if showAll { opts += "a" }
            if longFormat { opts += "l" }
            if humanSizes { opts += "h" }
            if reverse { opts += "r" }
            if listSort == .size { opts += "S" }
            else if listSort == .time { opts += "t" }
            let opt = opts.isEmpty ? "" : "-\(opts)"
            let ps = cleanedPaths()
            if ps.isEmpty {
                return opt.isEmpty ? "ls" : "ls \(opt)"
            }
            let quoted = ps.map { ShellQuote.glob($0) }.joined(separator: " ")
            return opt.isEmpty ? "ls \(quoted)" : "ls \(opt) \(quoted)"
        case .changeDirectory:
            switch target {
            case .home: return "cd ~"
            case .root: return "cd /"
            case .path:
                let p = path.trimmingCharacters(in: .whitespaces)
                guard !p.isEmpty else { return nil }
                return "cd " + ShellQuote.path(p)
            }
        case .directoryStack:
            switch stackAction {
            case .push:
                let p = path.trimmingCharacters(in: .whitespaces)
                guard !p.isEmpty else { return nil }
                return "pushd " + ShellQuote.path(p)
            case .pop:
                return "popd"
            }
        case .makeDirectory:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            return "mkdir" + (createParents ? " -p" : "") + " " + ShellQuote.path(p)
        case .removeDirectory:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            return "rmdir" + (createParents ? " -p" : "") + " " + ShellQuote.path(p)
        case .manual:
            let t = topic.trimmingCharacters(in: .whitespaces)
            guard !t.isEmpty else { return nil }
            switch manualMode {
            case .full:
                var cmd = "man " + ShellQuote.quote(t)
                if section > 0 { cmd += " \(section)" }
                return cmd
            case .short:
                return "whatis " + ShellQuote.quote(t)
            }
        case .text:
            let t = trimmedText()
            guard !t.isEmpty else { return nil }
            if !t.contains("\n") {
                return "echo " + ShellQuote.quote(t)
            }
            return "cat " + ShellQuote.heredoc(t).redirect
        case .saveToFile:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            return (append ? ">> " : "> ") + ShellQuote.path(p)
        case .fileType:
            let ps = cleanedPaths()
            guard !ps.isEmpty else { return nil }
            let needsDashDash = ps.contains { $0.hasPrefix("-") }
            let quoted = ps.map { ShellQuote.glob($0) }.joined(separator: " ")
            return needsDashDash ? "file -- \(quoted)" : "file \(quoted)"
        case .download:
            let u = url.trimmingCharacters(in: .whitespaces)
            guard u.hasPrefix("http://") || u.hasPrefix("https://") || u.hasPrefix("ftp://") else { return nil }
            return "wget " + ShellQuote.quote(u)
        case .touchFile:
            let ps = cleanedPaths()
            guard !ps.isEmpty else { return nil }
            var cmd = "touch"
            if setTime {
                let fmt = DateFormatter()
                fmt.locale = Locale(identifier: "en_US_POSIX")
                fmt.dateFormat = "yyyyMMddHHmm"
                cmd += " -t " + fmt.string(from: time)
            }
            let needsDashDash = ps.contains { $0.hasPrefix("-") }
            if needsDashDash { cmd += " --" }
            cmd += " " + ps.map { ShellQuote.path($0) }.joined(separator: " ")
            return cmd
        case .copy:
            let srcs = cleanedPaths()
            let dst = path.trimmingCharacters(in: .whitespaces)
            guard !srcs.isEmpty, !dst.isEmpty else { return nil }
            var cmd = "cp"
            if recursive { cmd += " -r" }
            let needsDashDash = srcs.contains { $0.hasPrefix("-") } || dst.hasPrefix("-")
            if needsDashDash { cmd += " --" }
            cmd += " " + srcs.map { ShellQuote.glob($0) }.joined(separator: " ") + " " + ShellQuote.path(dst)
            return cmd
        case .move:
            let srcs = cleanedPaths()
            let dst = path.trimmingCharacters(in: .whitespaces)
            guard !srcs.isEmpty, !dst.isEmpty else { return nil }
            var cmd = "mv"
            let needsDashDash = srcs.contains { $0.hasPrefix("-") } || dst.hasPrefix("-")
            if needsDashDash { cmd += " --" }
            cmd += " " + srcs.map { ShellQuote.glob($0) }.joined(separator: " ") + " " + ShellQuote.path(dst)
            return cmd
        case .remove:
            let ps = cleanedPaths()
            guard !ps.isEmpty else { return nil }
            var opts = ""
            if recursive && force { opts = " -rf" }
            else if recursive { opts = " -r" }
            else if force { opts = " -f" }
            let needsDashDash = ps.contains { $0.hasPrefix("-") }
            var cmd = "rm" + opts
            if needsDashDash { cmd += " --" }
            cmd += " " + ps.map { ShellQuote.glob($0) }.joined(separator: " ")
            return cmd
        case .rename:
            let ps = cleanedPaths()
            guard !text.isEmpty, !ps.isEmpty else { return nil }
            let specials: Set<Character> = ["\\", "/", ".", "*", "+", "?", "(", ")", "[", "]", "{", "}", "^", "$", "|"]
            var pattern = ""
            for ch in text {
                if specials.contains(ch) { pattern.append("\\") }
                pattern.append(ch)
            }
            if onlyAtEnd { pattern += "$" }
            var repl = ""
            for ch in replacement {
                if "\\/$@&".contains(ch) { repl.append("\\") }
                repl.append(ch)
            }
            let expr = "s/\(pattern)/\(repl)/"
            let needsDashDash = ps.contains { $0.hasPrefix("-") }
            var cmd = "rename " + ShellQuote.quote(expr)
            if needsDashDash { cmd += " --" }
            cmd += " " + ps.map { ShellQuote.glob($0) }.joined(separator: " ")
            return cmd
        }
    }

    var directoryAction: DirectoryAction? {
        switch kind {
        case .changeDirectory:
            switch target {
            case .home: return .cd("~")
            case .root: return .cd("/")
            case .path:
                let p = path.trimmingCharacters(in: .whitespaces)
                guard !p.isEmpty else { return nil }
                return .cd(p)
            }
        case .directoryStack:
            switch stackAction {
            case .push:
                let p = path.trimmingCharacters(in: .whitespaces)
                guard !p.isEmpty else { return nil }
                return .pushd(p)
            case .pop:
                return .popd
            }
        default:
            return nil
        }
    }

    var displayCommand: String? { command }
}

func pipelineCommand(_ blocks: [Block]) -> String? {
    guard !blocks.isEmpty else { return nil }
    if blocks.contains(where: { $0.kind == .saveToFile }) {
        guard blocks.last?.kind == .saveToFile else { return nil }
    }
    let body: [Block]
    let sink: Block?
    if blocks.last?.kind == .saveToFile {
        sink = blocks.last
        body = Array(blocks.dropLast())
        if body.isEmpty { return nil }
    } else {
        sink = nil
        body = blocks
    }
    guard let first = body.first, first.kind.isSource else { return nil }
    if first.kind.isWrite {
        guard sink == nil, body.count == 1 else { return nil }
    } else {
        for b in body.dropFirst() {
            guard b.kind.category == .filter else { return nil }
        }
    }
    var cmds: [String] = []
    for b in body {
        guard let c = b.command else { return nil }
        cmds.append(c)
    }
    var result = cmds.joined(separator: " | ")
    if let sink {
        guard let c = sink.command else { return nil }
        result += " " + c
    }
    if let trailer = body.first?.heredocTrailer {
        result += trailer
    }
    return result
}

func pipelineIsWrite(_ blocks: [Block]) -> Bool {
    guard let first = blocks.first else { return false }
    if first.kind.isWrite { return true }
    if blocks.last?.kind == .saveToFile { return true }
    return false
}

func pipelineAction(_ blocks: [Block]) -> DirectoryAction? {
    guard let first = blocks.first else { return nil }
    return first.directoryAction
}

func pipelineDisplay(_ blocks: [Block]) -> String {
    pipelineCommand(blocks) ?? ""
}
```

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
        if kind.isNavigation || kind.isWrite {
            blocks = [block]
            return
        }
        if kind.isSource {
            if let first = blocks.first, first.kind.isNavigation || first.kind.isWrite {
                blocks = [block]
            } else if blocks.first?.kind.isSource == true {
                blocks[0] = block
            } else {
                blocks.insert(block, at: 0)
            }
        } else {
            if let first = blocks.first, first.kind.isNavigation || first.kind.isWrite {
                return
            }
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

        if let first = blocks.first, first.kind.isWrite {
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

說明：`WorkspaceModel.swift` 本身沒有邏輯錯誤，只是依賴 `DirectoryAction` 型別；已在 `Blocks.swift` 補上該 enum，並讓 `directoryAction`/`pipelineAction` 回傳它（`pipelineDisplay` 維持回傳 `String`）。`makeDirectory`/`removeDirectory` 不再回傳 `directoryAction`（它們是寫入拼塊，走確認流程），這與 `WorkspaceModel` 的 switch 相符。