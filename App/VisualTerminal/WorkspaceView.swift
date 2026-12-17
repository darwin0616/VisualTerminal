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
