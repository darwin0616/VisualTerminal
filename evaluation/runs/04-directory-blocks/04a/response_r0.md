```swift
// File: Blocks.swift
import Foundation
import VisualTerminalCore

enum BlockKind: String, CaseIterable, Identifiable, Sendable {
    case containerList, containerLogs, readFile
    case search, replace, head, tail, countLines, sort, unique
    case currentDirectory, listDirectory, changeDirectory, directoryStack, makeDirectory, removeDirectory
    case manual

    var id: String { rawValue }

    var category: BlockCategory {
        switch self {
        case .containerList, .containerLogs, .readFile: return .source
        case .search, .replace, .head, .tail, .countLines, .sort, .unique: return .filter
        case .currentDirectory, .listDirectory, .changeDirectory, .directoryStack, .makeDirectory, .removeDirectory: return .directory
        case .manual: return .help
        }
    }

    var isSource: Bool {
        switch self {
        case .containerList, .containerLogs, .readFile,
             .currentDirectory, .listDirectory, .makeDirectory, .removeDirectory, .manual:
            return true
        default: return false
        }
    }

    var isNavigation: Bool {
        switch self {
        case .changeDirectory, .directoryStack: return true
        default: return false
        }
    }

    var isWrite: Bool {
        switch self {
        case .makeDirectory, .removeDirectory: return true
        default: return false
        }
    }

    var title: String {
        switch self {
        case .containerList: return "容器清單"
        case .containerLogs: return "容器日誌"
        case .readFile: return "讀取檔案"
        case .search: return "搜尋"
        case .replace: return "取代"
        case .head: return "前幾行"
        case .tail: return "後幾行"
        case .countLines: return "計算行數"
        case .sort: return "排序"
        case .unique: return "去除重複"
        case .currentDirectory: return "目前位置"
        case .listDirectory: return "列出目錄"
        case .changeDirectory: return "切換目錄"
        case .directoryStack: return "目錄堆疊"
        case .makeDirectory: return "建立目錄"
        case .removeDirectory: return "刪除空目錄"
        case .manual: return "說明文件"
        }
    }

    var symbol: String {
        switch self {
        case .containerList: return "shippingbox"
        case .containerLogs: return "doc.text"
        case .readFile: return "folder"
        case .search: return "magnifyingglass"
        case .replace: return "text.badge.checkmark"
        case .head: return "arrow.up.to.line"
        case .tail: return "arrow.down.to.line"
        case .countLines: return "number"
        case .sort: return "arrow.up.arrow.down"
        case .unique: return "list.remove"
        case .currentDirectory: return "location"
        case .listDirectory: return "list.bullet"
        case .changeDirectory: return "arrow.right.circle"
        case .directoryStack: return "stack"
        case .makeDirectory: return "folder.badge.plus"
        case .removeDirectory: return "folder.badge.minus"
        case .manual: return "book"
        }
    }

    var summary: String {
        switch self {
        case .containerList: return "列出伺服器上的 docker 容器"
        case .containerLogs: return "讀取指定容器的日誌"
        case .readFile: return "讀取伺服器上的檔案內容"
        case .search: return "篩選含有（或不含）指定文字的行"
        case .replace: return "把文字取代成另一段文字"
        case .head: return "只保留前幾行"
        case .tail: return "只保留後幾行"
        case .countLines: return "計算輸出的行數"
        case .sort: return "依字母或數字排序"
        case .unique: return "去除重複的行"
        case .currentDirectory: return "顯示目前所在的目錄"
        case .listDirectory: return "列出目錄中的檔案與資料夾"
        case .changeDirectory: return "切換到指定目錄"
        case .directoryStack: return "推入或取出目錄堆疊"
        case .makeDirectory: return "建立新的目錄"
        case .removeDirectory: return "刪除空的目錄"
        case .manual: return "查詢指令或檔案的說明"
        }
    }
}

enum BlockCategory: String, CaseIterable, Identifiable, Sendable {
    case source, filter, directory, help

    var id: String { rawValue }

    var title: String {
        switch self {
        case .source: return "資料來源"
        case .filter: return "過濾與處理"
        case .directory: return "目錄"
        case .help: return "說明"
        }
    }
}

enum ContainerColumn: String, CaseIterable, Identifiable, Sendable {
    case name, image, status, ports

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name: return "名稱"
        case .image: return "映像"
        case .status: return "狀態"
        case .ports: return "Port"
        }
    }

    var template: String {
        switch self {
        case .name: return "{{.Names}}"
        case .image: return "{{.Image}}"
        case .status: return "{{.Status}}"
        case .ports: return "{{.Ports}}"
        }
    }
}

enum DirectoryTargetKind: String, CaseIterable, Identifiable, Sendable {
    case home, parent, root, previous, path

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "家目錄"
        case .parent: return "上一層"
        case .root: return "根目錄"
        case .previous: return "上一個位置"
        case .path: return "指定路徑"
        }
    }
}

enum StackAction: String, CaseIterable, Identifiable, Sendable {
    case push, pop

    var id: String { rawValue }

    var title: String {
        switch self {
        case .push: return "推入並切換（pushd）"
        case .pop: return "取出並返回（popd）"
        }
    }
}

enum ManualMode: String, CaseIterable, Identifiable, Sendable {
    case full, summary, keyword, location

    var id: String { rawValue }

    var title: String {
        switch self {
        case .full: return "完整說明（man）"
        case .summary: return "一行簡介（whatis）"
        case .keyword: return "關鍵字搜尋（man -k）"
        case .location: return "檔案位置（whereis）"
        }
    }
}

enum DirectoryAction: Equatable, Sendable {
    case cd(DirectoryTarget)
    case pushd(String)
    case popd
}

struct Block: Identifiable, Equatable, Sendable {
    let id: UUID
    var kind: BlockKind
    var includeStopped = true
    var columns: [ContainerColumn] = [.name, .status]
    var container = ""
    var path = ""
    var text = ""
    var replacement = ""
    var ignoreCase = true
    var invert = false
    var useRegex = false
    var count = 10
    var reverse = false
    var numeric = false
    var paths: [String] = [""]
    var showAll = false
    var longFormat = false
    var humanSizes = false
    var target: DirectoryTargetKind = .path
    var createParents = false
    var stackAction: StackAction = .push
    var topic = ""
    var manualMode: ManualMode = .full
    var section = 0

    init(kind: BlockKind) {
        self.id = UUID()
        self.kind = kind
        if kind == .containerLogs {
            self.count = 100
        }
    }

    var command: String? {
        switch kind {
        case .containerList:
            guard !columns.isEmpty else { return nil }
            let ordered = ContainerColumn.allCases.filter { columns.contains($0) }
            let format = ordered.map(\.template).joined(separator: "\\t")
            var cmd = "docker ps"
            if includeStopped { cmd += " -a" }
            cmd += " --format " + ShellQuote.quote(format)
            return cmd
        case .containerLogs:
            let c = container.trimmingCharacters(in: .whitespaces)
            guard !c.isEmpty, count >= 1 else { return nil }
            return "docker logs --tail \(count) " + ShellQuote.quote(c) + " 2>&1"
        case .readFile:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            if p.hasPrefix("~/") {
                let rest = String(p.dropFirst(2))
                return "cat ~/" + ShellQuote.quote(rest)
            }
            return "cat " + ShellQuote.quote(p)
        case .search:
            guard !text.isEmpty else { return nil }
            var cmd = "grep"
            if ignoreCase { cmd += " -i" }
            if invert { cmd += " -v" }
            cmd += useRegex ? " -E" : " -F"
            cmd += " -- " + ShellQuote.quote(text)
            return cmd
        case .replace:
            guard !text.isEmpty else { return nil }
            let pattern = "s/" + escapeFind(text) + "/" + escapeReplacement(replacement) + "/g"
            return "sed " + ShellQuote.quote(pattern)
        case .head:
            guard count >= 1 else { return nil }
            return "head -n \(count)"
        case .tail:
            guard count >= 1 else { return nil }
            return "tail -n \(count)"
        case .countLines:
            return "wc -l"
        case .sort:
            var cmd = "sort"
            if reverse { cmd += " -r" }
            if numeric { cmd += " -n" }
            return cmd
        case .unique:
            return "sort -u"
        case .currentDirectory:
            return "pwd"
        case .listDirectory:
            var opts = ""
            if showAll { opts += "a" }
            if longFormat { opts += "l" }
            if humanSizes { opts += "h" }
            let cleaned = paths
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            var cmd = "ls"
            if !opts.isEmpty { cmd += " -" + opts }
            if !cleaned.isEmpty {
                if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
                cmd += " " + cleaned.map { ShellQuote.path($0) }.joined(separator: " ")
            }
            return cmd
        case .changeDirectory, .directoryStack:
            return nil
        case .makeDirectory:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            var cmd = "mkdir"
            if createParents { cmd += " -p" }
            if p.hasPrefix("-") { cmd += " --" }
            cmd += " " + ShellQuote.path(p)
            return cmd
        case .removeDirectory:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            var cmd = "rmdir"
            if createParents { cmd += " -p" }
            if p.hasPrefix("-") { cmd += " --" }
            cmd += " " + ShellQuote.path(p)
            return cmd
        case .manual:
            let t = topic.trimmingCharacters(in: .whitespaces)
            guard !t.isEmpty else { return nil }
            switch manualMode {
            case .full:
                var cmd = "MANPAGER=cat MANWIDTH=80 man"
                if (1...9).contains(section) { cmd += " \(section)" }
                cmd += " " + ShellQuote.quote(t) + " | col -bx"
                return cmd
            case .summary:
                return "whatis " + ShellQuote.quote(t)
            case .keyword:
                return "man -k " + ShellQuote.quote(t)
            case .location:
                return "whereis -m " + ShellQuote.quote(t)
            }
        }
    }

    var directoryAction: DirectoryAction? {
        switch kind {
        case .changeDirectory:
            switch target {
            case .home: return .cd(.home)
            case .parent: return .cd(.parent)
            case .root: return .cd(.root)
            case .previous: return .cd(.previous)
            case .path:
                let p = path.trimmingCharacters(in: .whitespaces)
                return p.isEmpty ? nil : .cd(.path(p))
            }
        case .directoryStack:
            switch stackAction {
            case .push:
                let p = path.trimmingCharacters(in: .whitespaces)
                return p.isEmpty ? nil : .pushd(p)
            case .pop:
                return .popd
            }
        default:
            return nil
        }
    }

    var displayCommand: String? {
        switch kind {
        case .changeDirectory:
            switch target {
            case .home: return "cd"
            case .parent: return "cd .."
            case .root: return "cd /"
            case .previous: return "cd -"
            case .path:
                let p = path.trimmingCharacters(in: .whitespaces)
                return p.isEmpty ? nil : "cd " + ShellQuote.path(p)
            }
        case .directoryStack:
            switch stackAction {
            case .push:
                let p = path.trimmingCharacters(in: .whitespaces)
                return p.isEmpty ? nil : "pushd " + ShellQuote.path(p)
            case .pop:
                return "popd"
            }
        default:
            return command
        }
    }
}

func escapeFind(_ s: String) -> String {
    var result = ""
    for ch in s {
        if "\\\\/.*[]^$".contains(ch) {
            result.append("\\")
        }
        result.append(ch)
    }
    return result
}

func escapeReplacement(_ s: String) -> String {
    var result = ""
    for ch in s {
        if ch == "\\" || ch == "/" || ch == "&" {
            result.append("\\")
        }
        result.append(ch)
    }
    return result
}

func pipelineCommand(_ blocks: [Block]) -> String? {
    guard let first = blocks.first, first.kind.isSource else { return nil }
    if first.kind.isWrite {
        guard blocks.count == 1 else { return nil }
    } else {
        guard blocks.dropFirst().allSatisfy({ $0.kind.category == .filter }) else { return nil }
    }
    var commands: [String] = []
    for block in blocks {
        guard let cmd = block.command else { return nil }
        commands.append(cmd)
    }
    return commands.joined(separator: " | ")
}

func pipelineAction(_ blocks: [Block]) -> DirectoryAction? {
    guard blocks.count == 1, blocks[0].kind.isNavigation else { return nil }
    return blocks[0].directoryAction
}

func pipelineDisplay(_ blocks: [Block]) -> String? {
    if pipelineAction(blocks) != nil {
        return blocks.first?.displayCommand
    }
    return pipelineCommand(blocks)
}
```

```swift
// File: PipelineEditorView.swift
import SwiftUI

struct PipelineEditorView: View {
    let model: WorkspaceModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(Array(model.blocks.enumerated()), id: \.element.id) { index, block in
                        BlockCard(block: block, index: index, model: model)
                        if index < model.blocks.count - 1 {
                            Image(systemName: "arrow.down")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            Divider()

            HStack(alignment: .center, spacing: 12) {
                Text(model.command ?? "請完成拼塊設定")
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .foregroundStyle(model.command == nil ? .secondary : .primary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if model.isRunning {
                    Button("停止") { model.stop() }
                        .keyboardShortcut(.return, modifiers: [.command])
                } else {
                    Button("執行") { model.run() }
                        .keyboardShortcut(.return, modifiers: [.command])
                        .disabled(model.command == nil)
                }
            }
        }
        .padding()
    }
}

private struct BlockCard: View {
    let block: Block
    let index: Int
    let model: WorkspaceModel

    private func setField<T>(_ keyPath: WritableKeyPath<Block, T>, _ value: T) {
        guard let i = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[i][keyPath: keyPath] = value
    }

    private func binding<T>(_ keyPath: WritableKeyPath<Block, T>) -> Binding<T> {
        Binding(
            get: { model.blocks.first(where: { $0.id == block.id })?[keyPath: keyPath] ?? block[keyPath: keyPath] },
            set: { setField(keyPath, $0) }
        )
    }

    private func setColumns(_ cols: [ContainerColumn]) {
        guard let i = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[i].columns = cols
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: block.kind.symbol)
                Text(block.kind.title)
                    .font(.headline)
                Spacer()
                if !block.kind.isSource {
                    Button { model.move(block.id, up: true) } label: {
                        Image(systemName: "chevron.up")
                    }
                    .disabled(index <= 1)
                    .help("上移")
                    Button { model.move(block.id, up: false) } label: {
                        Image(systemName: "chevron.down")
                    }
                    .disabled(index >= model.blocks.count - 1)
                    .help("下移")
                }
                Button(role: .destructive) { model.remove(block.id) } label: {
                    Image(systemName: "trash")
                }
                .help("刪除")
            }

            controls
        }
        .padding(10)
        .background(Color(nsColor: .textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    @ViewBuilder
    private var controls: some View {
        switch block.kind {
        case .containerList:
            Toggle("包含已停止的容器", isOn: binding(\.includeStopped))
            HStack(spacing: 12) {
                ForEach(ContainerColumn.allCases) { col in
                    Toggle(col.title, isOn: Binding(
                        get: { block.columns.contains(col) },
                        set: { on in
                            var cols = block.columns
                            if on {
                                if !cols.contains(col) { cols.append(col) }
                            } else {
                                cols.removeAll { $0 == col }
                            }
                            setColumns(cols)
                        }
                    ))
                }
            }
        case .containerLogs:
            HStack {
                Picker("容器", selection: binding(\.container)) {
                    Text("選擇容器").tag("")
                    ForEach(model.containers, id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
                .frame(maxWidth: 260)
                Button {
                    Task { await model.loadContainers() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .help("重新整理容器清單")
            }
            Stepper("行數：\(block.count)", value: binding(\.count), in: 1...10000)
        case .readFile:
            TextField("檔案路徑（例如 ~/logs/app.log）", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
        case .search:
            TextField("要找的文字", text: binding(\.text))
                .textFieldStyle(.roundedBorder)
            Toggle("不分大小寫", isOn: binding(\.ignoreCase))
            Toggle("排除含有的行", isOn: binding(\.invert))
            Toggle("使用正規表示式", isOn: binding(\.useRegex))
        case .replace:
            TextField("找", text: binding(\.text))
                .textFieldStyle(.roundedBorder)
            TextField("取代成", text: binding(\.replacement))
                .textFieldStyle(.roundedBorder)
        case .head, .tail:
            Stepper("行數：\(block.count)", value: binding(\.count), in: 1...10000)
        case .sort:
            Toggle("由大到小", isOn: binding(\.reverse))
            Toggle("依數字大小", isOn: binding(\.numeric))
        case .countLines, .unique:
            Text(block.kind.summary)
                .font(.caption)
                .foregroundStyle(.secondary)
        default:
            Text(block.kind.summary)
                .foregroundStyle(.secondary)
        }
    }
}
```

說明：`Blocks.swift` 新增 7 種拼塊、`BlockCategory`、`isSource`/`isNavigation`/`isWrite`、`directoryAction`/`displayCommand`、`pipelineAction`/`pipelineDisplay`，並讓 `pipelineCommand` 支援寫入拼塊單獨使用。`PipelineEditorView.swift` 只在 `switch` 末尾加了 `default` 分支，其餘未動。