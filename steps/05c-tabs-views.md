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
