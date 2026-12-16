請讓 VisualTerminal 的畫面支援「一行多個指令」與「背景執行」（第 13 章）。**只修改這 4 個檔案**：`BlockCard.swift`、`PipelineEditorView.swift`、`OutputLogView.swift`、`WorkspaceView.swift`，其他檔案都不要動，也不要輸出。沒有提到的地方保持原樣。

`WorkspaceModel` 已經有：`func canMove(_ id: UUID, up: Bool) -> Bool`、`func clearBlocks()`、`func stopBackground(_ id: UUID)`、`func stopAll()`、`var hasBackground: Bool`。`LogEntry` 有 `background: Bool`。

## 一、BlockCard.swift
1. 上移按鈕的 `.disabled(…)` 改成 `.disabled(!model.canMove(block.id, up: true))`，下移改成 `.disabled(!model.canMove(block.id, up: false))`。
2. 連接拼塊與背景執行（`block.kind.isConnector || block.kind == .background`）的卡片底色改成 `Color.accentColor.opacity(0.15)`，其他仍是 `Color(nsColor: .textBackgroundColor)`。

## 二、PipelineEditorView.swift
1. 兩塊之間的 `arrow.down` 圖示：前後兩塊任何一塊是連接拼塊或「背景執行」時不顯示。
2. `ScrollView` 的上面加一列 `HStack`：`Text("拼塊").font(.headline)`、`Spacer()`、`Button("清空拼塊") { model.clearBlocks() }`（`.disabled(model.blocks.isEmpty)`、`.accessibilityIdentifier("clearBlocksButton")`）。
3. 加入新拼塊時自動捲到最後一塊：用 `ScrollViewReader` 包住 `ScrollView`，`BlockCard` 加上 `.id(block.id)`，`.onChange(of: model.blocks.count)` 在數量**變多**時 `proxy.scrollTo(最後一塊的 id, anchor: .bottom)`。

## 三、OutputLogView.swift（只改 `LogEntryView`）
1. 執行中的文字：`entry.background` 時顯示「背景執行中…」，其他仍是「執行中…」。
2. 停止按鈕：`entry.background` 時呼叫 `model.stopBackground(entry.id)`，其他仍是 `model.stop()`。
3. 輸入欄的條件改成 `entry.running && !entry.background && model.acceptsInput`。

## 四、WorkspaceView.swift
1. 中斷連線按鈕裡的 `for tab in tabs.tabs where tab.isRunning { tab.stop() }` 改成 `for tab in tabs.tabs { tab.stopAll() }`。
2. 分頁按鈕的圖示：`tab.isRunning` 顯示綠點（不變）；否則 `tab.hasBackground` 時顯示 `Image(systemName: "moon.fill")`（`.font(.system(size: 9))`、`.foregroundStyle(.green)`）；都不是才顯示 `terminal`。

請輸出完整的 4 個檔案，每個檔案前一行寫 `// File: 檔名`。

【目前專案的檔案】
```swift
// File: BlockCard.swift
// File: BlockCard.swift
// 管線中的一張拼塊卡片：標題列（名稱、寫入標籤、上移下移、刪除）與欄位綁定用的小工具；各拼塊的參數畫面在 BlockControls.swift
import SwiftUI

struct BlockCard: View {
    let block: Block
    let index: Int
    let model: WorkspaceModel

    func setField<T>(_ keyPath: WritableKeyPath<Block, T>, _ value: T) {
        guard let i = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[i][keyPath: keyPath] = value
    }

    func binding<T>(_ keyPath: WritableKeyPath<Block, T>) -> Binding<T> {
        Binding(
            get: { model.blocks.first(where: { $0.id == block.id })?[keyPath: keyPath] ?? block[keyPath: keyPath] },
            set: { setField(keyPath, $0) }
        )
    }

    func setColumns(_ cols: [ContainerColumn]) {
        guard let i = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[i].columns = cols
    }

    func pathsBinding(_ i: Int) -> Binding<String> {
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

    func removePath(_ i: Int) {
        guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        guard model.blocks[bi].paths.count > 1, i < model.blocks[bi].paths.count else { return }
        model.blocks[bi].paths.remove(at: i)
    }

    func addPath() {
        guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[bi].paths.append("")
    }

    func intFieldBinding(_ keyPath: WritableKeyPath<Block, Int>, range: ClosedRange<Int>) -> Binding<String> {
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
    func pathList(_ placeholder: String, addTitle: String = "加入路徑") -> some View {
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
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
```

```swift
// File: OutputLogView.swift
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
                            LogEntryView(entry: entry, model: model)
                                .id(entry.id)
                        }
                    }
                    .padding()
                }
                .onChange(of: model.log.last?.id) { _, _ in scrollToLast(proxy) }
                .onChange(of: model.log.last?.output) { _, _ in scrollToLast(proxy) }
                .onChange(of: model.log.last?.running) { _, _ in scrollToLast(proxy) }
                .onChange(of: model.acceptsInput) { _, _ in scrollToLast(proxy) }
            }
        }
        .padding()
        .background(Color(red: 0.13, green: 0.13, blue: 0.15))
        .foregroundStyle(.white)
    }

    private func scrollToLast(_ proxy: ScrollViewProxy) {
        if let last = model.log.last {
            proxy.scrollTo(last.id, anchor: .bottom)
        }
    }
}

private struct LogEntryView: View {
    let entry: LogEntry
    let model: WorkspaceModel

    @State private var answer = ""
    @FocusState private var answerFocused: Bool

    private var promptText: AttributedString {
        var result = AttributedString()
        if !entry.directory.isEmpty {
            var dir = AttributedString(entry.directory + " ")
            dir.foregroundColor = .secondary
            result.append(dir)
        }
        var cmd = AttributedString("$ " + entry.command)
        cmd.foregroundColor = .green
        result.append(cmd)
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ScrollView(.horizontal, showsIndicators: false) {
                Text(promptText)
                    .font(.system(.callout, design: .monospaced))
                    .fixedSize(horizontal: true, vertical: false)
            }
            if !entry.output.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    Text(entry.output)
                        .font(.system(.callout, design: .monospaced))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
            HStack(spacing: 6) {
                if entry.running {
                    ProgressView()
                        .controlSize(.small)
                    Text("執行中…")
                    Button("停止") { model.stop() }
                        .controlSize(.small)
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
            if entry.running && model.acceptsInput {
                HStack(spacing: 6) {
                    Text(">")
                        .font(.system(.callout, design: .monospaced))
                        .foregroundStyle(.green)
                    TextField("輸入回答，例如 y，按 Return 送出", text: $answer)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.callout, design: .monospaced))
                        .frame(maxWidth: 320)
                        .focused($answerFocused)
                        .onSubmit(sendAnswer)
                        .accessibilityIdentifier("inputField")
                    Button("送出", action: sendAnswer)
                        .controlSize(.small)
                    Button("結束輸入（Ctrl-D）") { model.endInput() }
                        .controlSize(.small)
                }
                .onAppear { answerFocused = true }
            }
        }
    }

    private func sendAnswer() {
        model.sendInput(answer)
        answer = ""
        answerFocused = true
    }
}
```

```swift
// File: PipelineEditorView.swift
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
```

```swift
// File: WorkspaceView.swift
// File: WorkspaceView.swift
import SwiftUI
import VisualTerminalCore

struct WorkspaceView: View {
    @Environment(SessionModel.self) private var session
    @State private var tabs: WorkspaceTabs?

    var body: some View {
        Group {
            if let tabs {
                VStack(spacing: 0) {
                    tabBar(tabs: tabs)
                    Divider()
                    if let startError = tabs.selected.startError {
                        Text("無法建立工作階段：\(startError)")
                            .foregroundStyle(.red)
                            .font(.callout)
                            .padding(.horizontal)
                            .padding(.top, 6)
                    }
                    HSplitView {
                        BlockPaletteView(model: tabs.selected)
                            .frame(minWidth: 200, idealWidth: 220, maxWidth: 260)
                        VSplitView {
                            PipelineEditorView(model: tabs.selected)
                            OutputLogView(model: tabs.selected)
                        }
                    }
                    .id(tabs.selectedID)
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
                    Text("目前位置：\(tabs?.selected.cwdDisplay ?? "~")")
                        .font(.system(.callout, design: .monospaced))
                }
                .accessibilityIdentifier("cwdLabel")
            }
            ToolbarItem(placement: .automatic) {
                Button("中斷連線") {
                    Task {
                        if let tabs {
                            for tab in tabs.tabs where tab.isRunning {
                                tab.stop()
                            }
                        }
                        await session.disconnect()
                    }
                }
                .accessibilityIdentifier("disconnectButton")
            }
        }
        .onAppear {
            if tabs == nil, let conn = session.connection {
                let t = WorkspaceTabs(connection: conn)
                tabs = t
                Task { await t.startFirst() }
            }
        }
        .alert(alertTitle, isPresented: Binding(
            get: { tabs?.selected.pendingConfirmation != nil },
            set: { if !$0 { tabs?.selected.cancelConfirmation() } }
        )) {
            if tabs?.selected.pendingIsDestructive == true {
                Button("刪除", role: .destructive) { tabs?.selected.confirmRun() }
            } else {
                Button("執行") { tabs?.selected.confirmRun() }
            }
            Button("取消", role: .cancel) { tabs?.selected.cancelConfirmation() }
        } message: {
            if let tabs, let pending = tabs.selected.pendingConfirmation {
                if tabs.selected.pendingIsDestructive {
                    Text("將在 \(tabs.selected.cwdDisplay) 執行：\n\(pending)\n刪除後無法復原。")
                } else {
                    Text("將在 \(tabs.selected.cwdDisplay) 執行：\n\(pending)")
                }
            }
        }
    }

    private var alertTitle: String {
        tabs?.selected.pendingIsDestructive == true ? "要永久刪除嗎？" : "要修改伺服器上的檔案嗎？"
    }

    private func tabBar(tabs: WorkspaceTabs) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(tabs.tabs, id: \.id) { tab in
                    tabButton(tab: tab, tabs: tabs)
                }
                Button {
                    Task { await tabs.addTab() }
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 26, height: 22)
                }
                .buttonStyle(.plain)
                .help("新增終端機分頁（⌘T）")
                .keyboardShortcut("t", modifiers: .command)
                .accessibilityIdentifier("addTabButton")
            }
            .padding(.horizontal, 8)
            .frame(height: 30)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func tabButton(tab: WorkspaceModel, tabs: WorkspaceTabs) -> some View {
        let isSelected = tab.id == tabs.selectedID
        return HStack(spacing: 6) {
            if tab.isRunning {
                Image(systemName: "circle.fill")
                    .font(.system(size: 7))
                    .foregroundStyle(.green)
            } else {
                Image(systemName: "terminal")
                    .font(.system(size: 10))
            }
            Text(tab.title)
                .font(.callout)
            Text(tab.cwdDisplay)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
            if tabs.tabs.count > 1 {
                Button {
                    tabs.close(tab.id)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .semibold))
                }
                .buttonStyle(.plain)
                .help("關閉分頁")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(
            isSelected ? Color.accentColor.opacity(0.18) : Color.clear,
            in: RoundedRectangle(cornerRadius: 6)
        )
        .contentShape(RoundedRectangle(cornerRadius: 6))
        .onTapGesture { tabs.select(tab.id) }
        .accessibilityIdentifier("tab-\(tab.title)")
    }
}
```

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。