前兩步你完成了目錄拼塊（Blocks.swift）與工作區模型（WorkspaceModel.swift），驗收全部通過。這一步做**畫面**，讓使用者能用滑鼠點選完成 Linux 課本第 8 章的練習。

**只修改這 4 個檔案**：`WorkspaceView.swift`、`BlockPaletteView.swift`、`PipelineEditorView.swift`、`OutputLogView.swift`。`Blocks.swift`、`WorkspaceModel.swift` 與其他檔案都不要動。

## 可以使用的模型 API（已完成，不要修改）
```swift
// WorkspaceModel（@MainActor @Observable）
func start() async                 // 建立工作階段並載入容器清單
var startError: String?            // start 失敗的原因
var cwdDisplay: String             // 目前位置（顯示用，例如 ~、/etc、~/dir1）
var command: String?               // 指令預覽（目錄操作也有等效指令，例如 cd /etc）；不完整時 nil
var canRun: Bool                   // 可以按「執行」
var pendingConfirmation: String?   // 不是 nil 時要顯示確認對話框
func confirmRun()
func cancelConfirmation()
// LogEntry 新增：var directory: String   // 執行時的目前位置（顯示用）

// Blocks.swift
BlockCategory.allCases            // .source、.filter、.directory、.help；title：資料來源、過濾與處理、目錄、說明
kind.category / kind.isSource / kind.isNavigation / kind.isWrite
block.paths: [String]             // 列出目錄的路徑（可多個）
block.showAll / longFormat / humanSizes: Bool
block.target: DirectoryTargetKind // .home .parent .root .previous .path；title：家目錄、上一層、根目錄、上一個位置、指定路徑
block.path: String                // 切換目錄（target == .path）、目錄堆疊（push）、建立目錄、刪除空目錄、讀取檔案共用
block.createParents: Bool         // 建立目錄／刪除空目錄的 -p
block.stackAction: StackAction    // .push .pop；title：推入並切換（pushd）、取出並返回（popd）
block.topic: String               // 說明文件
block.manualMode: ManualMode      // .full .summary .keyword .location；title 已有中文
block.section: Int                // 0 表示不指定，1～9
```

## 一、WorkspaceView.swift
1. `.onAppear` 建立 `WorkspaceModel` 後，改成呼叫 `Task { await m.start() }`（取代原本的 `loadContainers()`）。
2. 工具列（原本的 `.toolbar`）：在「已連線：…」右邊加一個 `ToolbarItem(placement: .navigation)`：`Image(systemName: "folder")` ＋ `Text("目前位置：\(model?.cwdDisplay ?? "~")")`，等寬字型，`.accessibilityIdentifier("cwdLabel")`。
3. `model?.startError` 不是 nil 時，在工作區最上方顯示一行紅色文字「無法建立工作階段：\(startError)」。
4. 寫入確認：`.alert("要修改伺服器上的檔案嗎？", isPresented:)`，isPresented 綁定 `model?.pendingConfirmation != nil`（set 為 false 時呼叫 `cancelConfirmation()`）。
   - 訊息：`Text("將在 \(cwdDisplay) 執行：\n\(pendingConfirmation)")`
   - 按鈕：「執行」→ `confirmRun()`；「取消」（`role: .cancel`）→ `cancelConfirmation()`。

## 二、BlockPaletteView.swift
- 改成依 `BlockCategory.allCases` 分成 4 個區塊（標題用 `category.title`），每區列出 `BlockKind.allCases.filter { $0.category == category }`。
- 拼塊變成 17 種，整個面板要包在 `ScrollView` 裡（視窗高度 600 時也能捲動看到全部）。
- 寫入拼塊（`isWrite`）的名稱右邊加一個小標籤 `Text("寫入")`：`.font(.caption2)`、黃色背景（`.background(.yellow.opacity(0.3), in: Capsule())`）、左右 padding 4。

## 三、PipelineEditorView.swift
1. 執行按鈕改成 `.disabled(!model.canRun)`。指令預覽維持顯示 `model.command`。
2. 「上移／下移」按鈕：只有 `.filter` 類的拼塊才顯示（目錄類、說明類、資料來源都不顯示）。
3. 寫入拼塊的卡片標題旁加和面板相同的黃色「寫入」標籤。
4. 拿掉上一步加的 `default:`，改成每一種都有參數畫面：
   - **currentDirectory**：`Text("顯示目前所在的完整路徑（pwd）")`，次要顏色。
   - **listDirectory**：
     - 每個路徑一列：`TextField("路徑（留空＝目前位置）", text: 第 i 個 paths)`，右邊有減號按鈕（`minus.circle`）刪除這一列，但至少保留一列。
     - 最下面一個「加入路徑」按鈕（`plus.circle`）在 paths 最後加一個空字串。
     - 三個 Toggle：「包含隱藏檔（-a）」綁 showAll、「詳細資料（-l）」綁 longFormat、「易讀大小（-h）」綁 humanSizes。
   - **changeDirectory**：`Picker("目標", selection: target)` 用 `.segmented` 樣式列出 5 個 DirectoryTargetKind；只有選「指定路徑」時才顯示 `TextField("路徑，例如 /etc、~/dir1、..", text: path)`。
   - **directoryStack**：`Picker("動作", selection: stackAction)`（`.segmented`）；只有 push 時顯示 `TextField("路徑", text: path)`。下面一行次要顏色小字：「pushd 會記住目前位置再切換；popd 回到最近記住的位置」。
   - **makeDirectory**：`TextField("目錄路徑，例如 ~/testdir", text: path)`＋ `Toggle("連同上層目錄一起建立（-p）", isOn: createParents)`。
   - **removeDirectory**：`TextField("目錄路徑（必須是空目錄）", text: path)`＋ `Toggle("連同空的上層目錄一起刪除（-p）", isOn: createParents)`。
   - **manual**：`TextField("指令或檔案名稱，例如 bash、passwd", text: topic)`、`Picker("模式", selection: manualMode)`（menu 樣式）；只有 `.full` 時顯示章節 `Picker("章節", selection: section)`：選項 0（顯示「不指定」）與 1～9（顯示數字，用 `String(n)`）。
   - 原本 10 種的參數畫面不要改。
5. 綁定一律用檔案裡已有的 `binding(\.欄位)` 輔助函式。`paths` 的第 i 個元素可以用 `Binding(get:set:)` 讀寫 `model.blocks[index].paths[i]`（先確認 index 與 i 都在範圍內）。

## 四、OutputLogView.swift
- 每筆紀錄的第一行從 `"$ " + entry.command` 改成像終端機的提示字元：`entry.directory` 不是空字串時顯示 `"\(entry.directory) $ \(entry.command)"`，否則維持 `"$ " + entry.command`。位置部分用較暗的顏色（例如 `.secondary`），`$ 指令` 維持原本的亮色。

請輸出 4 個完整檔案，每個檔案前一行寫 `// File: 檔名.swift`。
