```swift
// File: WorkspaceView.swift
import SwiftUI
import VisualTerminalCore

struct WorkspaceView: View {
    @Environment(SessionModel.self) private var session
    @State private var model: WorkspaceModel?

    var body: some View {
        Group {
            if let model {
                VStack(spacing: 0) {
                    if let startError = model.startError {
                        Text("無法建立工作階段：\(startError)")
                            .foregroundStyle(.red)
                            .font(.callout)
                            .padding(.horizontal)
                            .padding(.top, 6)
                    }
                    HSplitView {
                        BlockPaletteView(model: model)
                            .frame(minWidth: 200, idealWidth: 220, maxWidth: 260)
                        VSplitView {
                            PipelineEditorView(model: model)
                            OutputLogView(model: model)
                        }
                    }
                    .padding()
                }
            } else {
                ProgressView()
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                HStack(spacing: 6) {
                    Image(systemName: session.connection is LocalShell ? "desktopcomputer" : "network")
                    Text("已連線：\(session.connection?.displayName ?? "")")
                        .font(.headline)
                }
            }
            ToolbarItem(placement: .navigation) {
                HStack(spacing: 6) {
                    Image(systemName: "folder")
                    Text("目前位置：\(model?.cwdDisplay ?? "~")")
                        .font(.system(.callout, design: .monospaced))
                }
                .accessibilityIdentifier("cwdLabel")
            }
            ToolbarItem(placement: .automatic) {
                Button("中斷連線") {
                    Task {
                        if model?.isRunning == true { model?.stop() }
                        await session.disconnect()
                    }
                }
                .accessibilityIdentifier("disconnectButton")
            }
        }
        .onAppear {
            if model == nil, let conn = session.connection {
                let m = WorkspaceModel(connection: conn)
                model = m
                Task { await m.start() }
            }
        }
        .alert("要修改伺服器上的檔案嗎？", isPresented: Binding(
            get: { model?.pendingConfirmation != nil },
            set: { if !$0 { model?.cancelConfirmation() } }
        )) {
            Button("執行") { model?.confirmRun() }
            Button("取消", role: .cancel) { model?.cancelConfirmation() }
        } message: {
            if let model, let pending = model.pendingConfirmation {
                Text("將在 \(model.cwdDisplay) 執行：\n\(pending)")
            }
        }
    }
}
```

```swift
// File: BlockPaletteView.swift
import SwiftUI

struct BlockPaletteView: View {
    let model: WorkspaceModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(BlockCategory.allCases) { category in
                    paletteSection(title: category.title, kinds: BlockKind.allCases.filter { $0.category == category })
                }
                Spacer()
            }
            .padding()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private func paletteSection(title: String, kinds: [BlockKind]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
            ForEach(kinds) { kind in
                Button {
                    model.add(kind)
                } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: kind.symbol)
                            .frame(width: 20)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(kind.title)
                                    .font(.callout.weight(.medium))
                                if kind.isWrite {
                                    Text("寫入")
                                        .font(.caption2)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 1)
                                        .background(.yellow.opacity(0.3), in: Capsule())
                                }
                            }
                            Text(kind.summary)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(6)
                    .background(Color(nsColor: .textBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
            }
        }
    }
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
                        .disabled(!model.canRun)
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

    private func pathsBinding(_ i: Int) -> Binding<String> {
        Binding(
            get: {
                guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }),
                      i < model.blocks[bi].paths.count else { return block.paths[safe: i] ?? "" }
                return model.blocks[bi].paths[i]
            },
            set: { newValue in
                guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }),
                      i < model.blocks[bi].paths.count else { return }
                model.blocks[bi].paths[i] = newValue
            }
        )
    }

    private func removePath(_ i: Int) {
        guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        guard model.blocks[bi].paths.count > 1, i < model.blocks[bi].paths.count else { return }
        model.blocks[bi].paths.remove(at: i)
    }

    private func addPath() {
        guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[bi].paths.append("")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: block.kind.symbol)
                Text(block.kind.title)
                    .font(.headline)
                if block.kind.isWrite {
                    Text("寫入")
                        .font(.caption2)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(.yellow.opacity(0.3), in: Capsule())
                }
                Spacer()
                if block.kind.category == .filter {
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
        case .currentDirectory:
            Text("顯示目前所在的完整路徑（pwd）")
                .foregroundStyle(.secondary)
        case .listDirectory:
            ForEach(Array(block.paths.enumerated()), id: \.offset) { i, _ in
                HStack {
                    TextField("路徑（留空＝目前位置）", text: pathsBinding(i))
                        .textFieldStyle(.roundedBorder)
                    Button {
                        removePath(i)
                    } label: {
                        Image(systemName: "minus.circle")
                    }
                    .disabled(block.paths.count <= 1)
                    .help("刪除這一列")
                }
            }
            Button {
                addPath()
            } label: {
                Label("加入路徑", systemImage: "plus.circle")
            }
            .buttonStyle(.borderless)
            Toggle("包含隱藏檔（-a）", isOn: binding(\.showAll))
            Toggle("詳細資料（-l）", isOn: binding(\.longFormat))
            Toggle("易讀大小（-h）", isOn: binding(\.humanSizes))
        case .changeDirectory:
            Picker("目標", selection: binding(\.target)) {
                ForEach(DirectoryTargetKind.allCases) { t in
                    Text(t.title).tag(t)
                }
            }
            .pickerStyle(.segmented)
            if block.target == .path {
                TextField("路徑，例如 /etc、~/dir1、..", text: binding(\.path))
                    .textFieldStyle(.roundedBorder)
            }
        case .directoryStack:
            Picker("動作", selection: binding(\.stackAction)) {
                ForEach(StackAction.allCases) { a in
                    Text(a.title).tag(a)
                }
            }
            .pickerStyle(.segmented)
            if block.stackAction == .push {
                TextField("路徑", text: binding(\.path))
                    .textFieldStyle(.roundedBorder)
            }
            Text("pushd 會記住目前位置再切換；popd 回到最近記住的位置")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .makeDirectory:
            TextField("目錄路徑，例如 ~/testdir", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
            Toggle("連同上層目錄一起建立（-p）", isOn: binding(\.createParents))
        case .removeDirectory:
            TextField("目錄路徑（必須是空目錄）", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
            Toggle("連同空的上層目錄一起刪除（-p）", isOn: binding(\.createParents))
        case .manual:
            TextField("指令或檔案名稱，例如 bash、passwd", text: binding(\.topic))
                .textFieldStyle(.roundedBorder)
            Picker("模式", selection: binding(\.manualMode)) {
                ForEach(ManualMode.allCases) { m in
                    Text(m.title).tag(m)
                }
            }
            if block.manualMode == .full {
                Picker("章節", selection: binding(\.section)) {
                    Text("不指定").tag(0)
                    ForEach(1...9, id: \.self) { n in
                        Text(String(n)).tag(n)
                    }
                }
            }
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
```

```swift
// File: OutputLogView.swift
import SwiftUI

struct OutputLogView: View {
    let model: WorkspaceModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("輸出紀錄")
                    .font(.headline)
                Spacer()
                Button("清除紀錄") { model.clearLog() }
                    .disabled(model.log.isEmpty)
            }

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if model.log.isEmpty {
                            Text("尚無輸出紀錄")
                                .foregroundStyle(.secondary)
                                .padding(.top, 20)
                        }
                        ForEach(model.log) { entry in
                            LogEntryView(entry: entry)
                                .id(entry.id)
                        }
                    }
                    .padding()
                }
                .onChange(of: model.log.last?.output) { _, _ in
                    if let last = model.log.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
        }
        .padding()
        .background(Color(red: 0.13, green: 0.13, blue: 0.15))
        .foregroundStyle(.white)
    }
}

private struct LogEntryView: View {
    let entry: LogEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 0) {
                if !entry.directory.isEmpty {
                    Text(entry.directory + " ")
                        .foregroundStyle(.secondary)
                }
                Text("$ " + entry.command)
                    .foregroundStyle(.green)
            }
            .font(.system(.callout, design: .monospaced))
            if !entry.output.isEmpty {
                Text(entry.output)
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 6) {
                if entry.running {
                    ProgressView()
                        .controlSize(.small)
                    Text("執行中…")
                } else if entry.stopped {
                    Text("已停止")
                } else if let code = entry.exitCode {
                    Text("結束碼 " + String(code))
                } else {
                    Text("已結束")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}
```