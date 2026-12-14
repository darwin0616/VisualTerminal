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

    private func intFieldBinding(_ keyPath: WritableKeyPath<Block, Int>, range: ClosedRange<Int>) -> Binding<String> {
        Binding(
            get: {
                let current = model.blocks.first(where: { $0.id == block.id })?[keyPath: keyPath] ?? block[keyPath: keyPath]
                return String(current)
            },
            set: { newValue in
                let digits = newValue.filter(\.isNumber)
                guard let n = Int(digits) else { return }
                setField(keyPath, min(max(n, range.lowerBound), range.upperBound))
            }
        )
    }

    @ViewBuilder
    private func pathList(_ placeholder: String, addTitle: String = "加入路徑") -> some View {
        ForEach(Array(block.paths.enumerated()), id: \.offset) { i, _ in
            HStack {
                TextField(placeholder, text: pathsBinding(i))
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
            Label(addTitle, systemImage: "plus.circle")
        }
        .buttonStyle(.borderless)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: block.kind.symbol)
                Text(block.kind.title)
                    .font(.headline)
                if block.kind.isWrite {
                    if block.kind == .remove {
                        Text("刪除")
                            .font(.caption2)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(.red.opacity(0.3), in: Capsule())
                    } else {
                        Text("寫入")
                            .font(.caption2)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(.yellow.opacity(0.3), in: Capsule())
                    }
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
                    .disabled(index + 1 >= model.blocks.count || model.blocks[index + 1].kind.isSink)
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
            Picker("讀取方式", selection: binding(\.readMode)) {
                ForEach(ReadMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.menu)
            if block.readMode == .head || block.readMode == .tail {
                Stepper("行數：\(block.count)", value: binding(\.count), in: 1...10000)
            }
            pathList("檔案路徑，例如 /etc/passwd、~/logs/*.log", addTitle: "加入檔案")
            if block.readMode == .follow {
                Text("會一直執行並即時顯示新增的內容，按「停止」結束。要同時執行其他指令，請開新的終端機分頁（⌘T）。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if block.readMode == .pager {
                Text("App 的輸出紀錄本身就能捲動，效果和一次顯示全部相同。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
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
            pathList("路徑（留空＝目前位置）")
            Toggle("包含隱藏檔（-a）", isOn: binding(\.showAll))
            Toggle("詳細資料（-l）", isOn: binding(\.longFormat))
            Toggle("易讀大小（-h）", isOn: binding(\.humanSizes))
            Picker("排序", selection: binding(\.listSort)) {
                ForEach(ListSort.allCases, id: \.self) { sort in
                    Text(sort.title).tag(sort)
                }
            }
            .pickerStyle(.segmented)
            Toggle("反向排序（-r）", isOn: binding(\.reverse))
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
        case .text:
            TextEditor(text: binding(\.text))
                .font(.system(.body, design: .monospaced))
                .frame(minHeight: 70, maxHeight: 160)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(.secondary.opacity(0.4)))
            Text("一行會用 echo；多行會整段送給 cat（不需要按 Ctrl-D）。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .saveToFile:
            TextField("檔案路徑，例如 count.txt、~/backup.txt", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
            Picker("寫入方式", selection: binding(\.append)) {
                Text("覆蓋（>）").tag(false)
                Text("附加到最後（>>）").tag(true)
            }
            .pickerStyle(.segmented)
        case .fileType:
            pathList("檔案路徑，例如 /bin/cat", addTitle: "加入檔案")
        case .download:
            TextField("網址，例如 http://…/wolf.jpg", text: binding(\.url))
                .textFieldStyle(.roundedBorder)
            Text("檔案會存到目前位置：\(model.cwdDisplay)")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .touchFile:
            pathList("檔名，例如 today.txt", addTitle: "加入檔案")
            Toggle("指定修改時間（-t）", isOn: binding(\.setTime))
            if block.setTime {
                DatePicker("時間", selection: binding(\.time), displayedComponents: [.date, .hourAndMinute])
            }
        case .copy:
            Text("來源").font(.caption)
            pathList("來源，例如 a.txt、~/dir/*", addTitle: "加入來源")
            TextField("目的地（檔名或目錄）", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
            Toggle("包含目錄與裡面的檔案（-r）", isOn: binding(\.recursive))
        case .move:
            Text("來源").font(.caption)
            pathList("來源，例如 a.txt、~/dir/*", addTitle: "加入來源")
            TextField("目的地：新檔名或目錄", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
        case .remove:
            pathList("要刪除的檔案或目錄", addTitle: "加入")
            Toggle("包含目錄與裡面的所有檔案（-r）", isOn: binding(\.recursive))
            Toggle("不詢問、忽略不存在的檔案（-f）", isOn: binding(\.force))
            Label("刪除後無法復原", systemImage: "exclamationmark.triangle")
                .foregroundStyle(.red)
                .font(.caption)
        case .rename:
            TextField("要找的文字，例如 .conf", text: binding(\.text))
                .textFieldStyle(.roundedBorder)
            TextField("換成，例如 .backup", text: binding(\.replacement))
                .textFieldStyle(.roundedBorder)
            Toggle("只換檔名結尾", isOn: binding(\.onlyAtEnd))
            pathList("要改名的檔案，例如 *.conf", addTitle: "加入")
            Text("需要伺服器有 rename 指令（Debian、Ubuntu 預設有；macOS 沒有）")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .copyBytes:
            TextField("來源，例如 /dev/zero、/dev/random", text: binding(\.source))
                .textFieldStyle(.roundedBorder)
            TextField("目的地檔案，例如 zeroes.txt", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
            HStack(spacing: 8) {
                Stepper("區塊大小：\(block.blockSize) bytes（bs）", value: binding(\.blockSize), in: 1...1_048_576)
                TextField("區塊大小", text: intFieldBinding(\.blockSize, range: 1...1_048_576))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 90)
                    .accessibilityIdentifier("blockSizeField")
            }
            HStack(spacing: 8) {
                Stepper("次數：\(block.count)（count）", value: binding(\.count), in: 1...1000)
                TextField("次數", text: intFieldBinding(\.count, range: 1...1000))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 90)
                    .accessibilityIdentifier("countField")
            }
            Text("共複製 \(block.blockSize * block.count) bytes。目的地檔案會被覆蓋；不能寫入 /dev/ 底下的裝置。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .byteDump:
            Picker("顯示方式", selection: binding(\.byteFormat)) {
                ForEach(ByteFormat.allCases, id: \.self) { format in
                    Text(format.title).tag(format)
                }
            }
            .pickerStyle(.segmented)
            pathList("檔案路徑，例如 zeroes.txt", addTitle: "加入檔案")
            Text("每行開頭是位置（八進位）；* 表示和上一行相同、省略不顯示。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .terminalDevice:
            Toggle("保持開啟，接收其他分頁送來的文字", isOn: binding(\.keepOpen))
            Text("會顯示這個分頁的終端機裝置（例如 /dev/pts/0）。在另一個分頁用「輸入文字」＋「存到檔案」，把檔案路徑填成這個裝置，文字就會出現在這裡。按「停止」結束。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
```

只改了「複製位元組（dd）」區塊：區塊大小與次數各加了一個數字輸入框（保留 Stepper 與原標籤文字），輸入時只取數字並夾在範圍內，非數字或空值不會寫入，避免值變成 0 或負數。