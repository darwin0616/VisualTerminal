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
                                    if kind == .remove {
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
    let model: WorkspaceModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    if !entry.directory.isEmpty {
                        Text(entry.directory + " ")
                            .foregroundStyle(.secondary)
                    }
                    Text("$ " + entry.command)
                        .foregroundStyle(.green)
                }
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
        }
    }
}
```

說明：分頁列用 `onTapGesture` 包住整個分頁（含關閉按鈕），關閉按鈕用獨立 `Button` 並在其內部處理，避免點關閉時也觸發選取。輸出與提示行改為水平捲動，執行中紀錄加了「停止」按鈕。