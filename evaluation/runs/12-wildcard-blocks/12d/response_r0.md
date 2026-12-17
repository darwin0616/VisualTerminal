```swift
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
                            for tab in tabs.tabs {
                                tab.stopAll()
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
                let details = tabs.selected.pendingDetails.map { "\n\n" + $0 } ?? ""
                if tabs.selected.pendingIsDestructive {
                    Text("將在 \(tabs.selected.cwdDisplay) 執行：\n\(pending)\(details)\n\n刪除後無法復原。")
                } else {
                    Text("將在 \(tabs.selected.cwdDisplay) 執行：\n\(pending)\(details)")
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
            } else if tab.hasBackground {
                Image(systemName: "moon.fill")
                    .font(.system(size: 9))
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
        if let prompt = entry.prompt {
            var p = AttributedString(prompt)
            p.foregroundColor = .secondary
            result.append(p)
            var cmd = AttributedString(entry.command)
            cmd.foregroundColor = .green
            result.append(cmd)
            return result
        }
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
                    Text(entry.background ? "背景執行中…" : "執行中…")
                    Button("停止") {
                        if entry.background {
                            model.stopBackground(entry.id)
                        } else {
                            model.stop()
                        }
                    }
                    .controlSize(.small)
                } else if entry.stopped {
                    Text("已停止")
                } else if let code = entry.exitCode {
                    Text("結束碼 " + String(code))
                } else {
                    Text("已結束")
                }
                if !entry.running && !entry.blocks.isEmpty {
                    Button {
                        model.reuse(entry.id)
                    } label: {
                        Label("放回拼塊", systemImage: "arrow.up.square")
                    }
                    .buttonStyle(.borderless)
                    .help("把這個指令的拼塊放回拼塊區")
                    .accessibilityLabel("放回拼塊")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            if entry.running && !entry.background && model.acceptsInput {
                HStack(spacing: 6) {
                    Text(">")
                        .font(.system(.callout, design: .monospaced))
                        .foregroundStyle(.green)
                    TextField("輸入回答或指令，按 Return 送出", text: $answer)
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