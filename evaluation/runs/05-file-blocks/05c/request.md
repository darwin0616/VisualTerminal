前兩步你完成了檔案拼塊（Blocks.swift）與終端機分頁的邏輯（WorkspaceModel.swift、WorkspaceTabs.swift），驗收全部通過。這一步做**分頁的畫面**與輸出紀錄的改善。

**只修改這 3 個檔案**：`WorkspaceView.swift`、`BlockPaletteView.swift`、`OutputLogView.swift`。其他檔案都不要動（拼塊的參數畫面下一步再做）。

## 可以使用的模型 API（已完成，不要修改）
```swift
// WorkspaceTabs（@MainActor @Observable）
init(connection: any CommandRunner)
var tabs: [WorkspaceModel]        // 唯讀
var selectedID: UUID
var selected: WorkspaceModel
var anyRunning: Bool
func startFirst() async
@discardableResult func addTab() async -> WorkspaceModel
func close(_ id: UUID)            // 只剩一個時不做事；執行中會先停止
func select(_ id: UUID)

// WorkspaceModel 新增
let id: UUID
var title: String                 // 「終端機 1」…
var pendingIsDestructive: Bool    // 等待確認的是「刪除」
// 其他（cwdDisplay、isRunning、startError、pendingConfirmation、confirmRun()、cancelConfirmation()、stop()…）不變

// Blocks.swift
BlockCategory.allCases            // 6 類：資料來源、過濾與處理、輸出、檔案、目錄、說明
kind.isWrite / kind == .remove
```

## 一、WorkspaceView.swift
1. `@State private var model: WorkspaceModel?` 改成 `@State private var tabs: WorkspaceTabs?`。`.onAppear` 建立 `WorkspaceTabs(connection: conn)` 後呼叫 `Task { await t.startFirst() }`。以下的「model」都是指 `tabs.selected`。
2. **分頁列**：在 `startError` 那一行的上面（VStack 最上方）加一列分頁，`ScrollView(.horizontal)` 裡的 HStack，高度約 30，背景 `Color(nsColor: .windowBackgroundColor)`，下面一條 `Divider()`。
   - 每個分頁是一個按鈕（`.buttonStyle(.plain)`，點了 `tabs.select(tab.id)`），內容是 HStack：
     - 執行中（`tab.isRunning`）顯示綠色的 `Image(systemName: "circle.fill")`（`.font(.system(size: 7))`），否則 `Image(systemName: "terminal")`。
     - `Text(tab.title)`，後面接次要顏色、等寬小字的 `Text(tab.cwdDisplay)`。
     - 分頁數量大於 1 時，最右邊一個 `xmark` 小按鈕（`.buttonStyle(.plain)`）呼叫 `tabs.close(tab.id)`，`.help("關閉分頁")`。
     - 左右 padding 10、上下 padding 4；選取中的分頁背景 `Color.accentColor.opacity(0.18)`，用 `RoundedRectangle(cornerRadius: 6)`。
     - `.accessibilityIdentifier("tab-\(tab.title)")`。
   - 分頁的最後面一個 `plus` 按鈕：`Task { await tabs.addTab() }`，`.help("新增終端機分頁（⌘T）")`，`.keyboardShortcut("t", modifiers: .command)`，`.accessibilityIdentifier("addTabButton")`。
3. 下面的 `HSplitView`（面板、拼塊、輸出）都改用 `tabs.selected`，並在 HSplitView 加上 `.id(tabs.selectedID)`，切換分頁時整個工作區換成那個分頁的內容。
4. 工具列：「目前位置」顯示 `tabs?.selected.cwdDisplay`。「中斷連線」先對每個 `isRunning` 的分頁呼叫 `stop()`，再 `await session.disconnect()`。
5. 確認對話框：改成綁定 `tabs?.selected.pendingConfirmation`。
   - `pendingIsDestructive` 時標題是「要永久刪除嗎？」，「執行」按鈕改成 `Button("刪除", role: .destructive)`；訊息多一行「刪除後無法復原。」。
   - 其他情況維持原本的標題「要修改伺服器上的檔案嗎？」與「執行」按鈕。
   - 訊息裡的位置用 `selected.cwdDisplay`。

## 二、BlockPaletteView.swift
- 寫入拼塊的標籤：`.remove` 改成紅色的「刪除」標籤（`.background(.red.opacity(0.3), in: Capsule())`），其他寫入拼塊維持黃色「寫入」。
- 其他不變（分類已經是 6 類，畫面會自動依 `BlockCategory.allCases` 顯示）。

## 三、OutputLogView.swift
1. **輸出不自動換行**：每筆紀錄的輸出文字（`entry.output`）改成不換行，放在 `ScrollView(.horizontal)` 裡（`Text(...).fixedSize(horizontal: true, vertical: false)`），太寬時可以左右捲動。原因：`man`、`ls -l` 這類固定寬度的輸出在窄視窗會被折成兩行，看起來像兩欄。
2. 提示字元那一行（`位置 $ 指令`）也改成不換行（`.fixedSize(horizontal: true, vertical: false)`）。指令可能有多行（多行文字輸入），照原樣顯示即可。
3. 執行中的紀錄：在「執行中…」右邊加一個小按鈕「停止」（`.controlSize(.small)`），呼叫 `model.stop()`。需要把 `model` 傳進 `LogEntryView`（或用 closure）。

請輸出 3 個完整檔案，每個檔案前一行寫 `// File: 檔名.swift`。

【目前專案的檔案】
```swift
// File: BlockPaletteView.swift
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

```swift
// File: WorkspaceView.swift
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

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。