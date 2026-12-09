前三步完成了檔案拼塊、終端機分頁與它們的畫面。最後一步：替新拼塊做**參數畫面**。

**只修改 `PipelineEditorView.swift`**，其他檔案都不要動。

## 可以使用的 API（已完成，不要修改）
```swift
// Blocks.swift：BlockKind 新增 text、saveToFile、fileType、download、touchFile、copy、move、remove、rename
kind.isSink                       // 只有 saveToFile
block.paths: [String]             // 讀取檔案、檔案類型、touch、複製／搬移的來源、刪除、批次改名的檔案
block.path: String                // 存到檔案的檔名、複製／搬移的目的地
block.text / block.replacement    // 輸入文字的內容；批次改名的「要找的文字」「換成」
block.readMode: ReadMode          // .all .reverse .head .tail .follow .strings .pager，有 title
block.count: Int                  // 前幾行／後幾行
block.listSort: ListSort          // .name .size .time，有 title
block.reverse: Bool               // 列出目錄的反向（-r）
block.append: Bool                // 存到檔案：附加
block.url: String
block.setTime: Bool / block.time: Date
block.recursive: Bool / block.force: Bool / block.onlyAtEnd: Bool
```
檔案裡已有的輔助函式：`binding(\.欄位)`、`pathsBinding(i)`、`removePath(i)`、`addPath()`。

## 一、共用的「路徑列表」
目前 `.listDirectory` 的路徑列表（每列一個 TextField＋減號按鈕，最下面「加入路徑」）抽成一個 private 函式：
```swift
@ViewBuilder private func pathList(_ placeholder: String, addTitle: String = "加入路徑") -> some View
```
`.listDirectory` 改用 `pathList("路徑（留空＝目前位置）")`，畫面和原本相同。

## 二、卡片標題列
1. 標題旁的標籤：`.remove` 顯示紅色「刪除」（`.red.opacity(0.3)`），其他寫入拼塊維持黃色「寫入」。
2. 「下移」按鈕：下一塊是 `isSink`（存到檔案）時也要停用（`index + 1 < model.blocks.count && model.blocks[index + 1].kind.isSink`）。

## 三、各拼塊的參數畫面（原本其他種類不要改）
- **readFile**（取代原本只有一個 TextField 的畫面）：
  - `Picker("讀取方式", selection: binding(\.readMode))`（menu 樣式，列出 `ReadMode.allCases` 的 title）。
  - `.head`、`.tail` 時：`Stepper("行數：\(block.count)", value: binding(\.count), in: 1...10000)`。
  - `pathList("檔案路徑，例如 /etc/passwd、~/logs/*.log", addTitle: "加入檔案")`。
  - `.follow` 時一行次要顏色小字：「會一直執行並即時顯示新增的內容，按「停止」結束。要同時執行其他指令，請開新的終端機分頁（⌘T）。」
  - `.pager` 時一行次要顏色小字：「App 的輸出紀錄本身就能捲動，效果和一次顯示全部相同。」
- **listDirectory**：原本的三個 Toggle 後面加：`Picker("排序", selection: binding(\.listSort))`（segmented）與 `Toggle("反向排序（-r）", isOn: binding(\.reverse))`。
- **text**：`TextEditor(text: binding(\.text))`，等寬字型，`.frame(minHeight: 70, maxHeight: 160)`，外框 `RoundedRectangle(cornerRadius: 4).stroke(.secondary.opacity(0.4))`。下面一行次要顏色小字：「一行會用 echo；多行會整段送給 cat（不需要按 Ctrl-D）。」
- **saveToFile**：`TextField("檔案路徑，例如 count.txt、~/backup.txt", text: binding(\.path))`＋ `Picker("寫入方式", selection: binding(\.append))`（segmented，兩個選項：`Text("覆蓋（>）").tag(false)`、`Text("附加到最後（>>）").tag(true)`）。
- **fileType**：`pathList("檔案路徑，例如 /bin/cat", addTitle: "加入檔案")`。
- **download**：`TextField("網址，例如 http://…/wolf.jpg", text: binding(\.url))`＋次要顏色小字「檔案會存到目前位置：\(model.cwdDisplay)」。
- **touchFile**：`pathList("檔名，例如 today.txt", addTitle: "加入檔案")`＋ `Toggle("指定修改時間（-t）", isOn: binding(\.setTime))`；`setTime` 時顯示 `DatePicker("時間", selection: binding(\.time), displayedComponents: [.date, .hourAndMinute])`。
- **copy**：`Text("來源").font(.caption)`＋ `pathList("來源，例如 a.txt、~/dir/*", addTitle: "加入來源")`＋ `TextField("目的地（檔名或目錄）", text: binding(\.path))`＋ `Toggle("包含目錄與裡面的檔案（-r）", isOn: binding(\.recursive))`。
- **move**：和 copy 相同但沒有 -r 的 Toggle，TextField 的提示是「目的地：新檔名或目錄」。
- **remove**：`pathList("要刪除的檔案或目錄", addTitle: "加入")`＋ `Toggle("包含目錄與裡面的所有檔案（-r）", isOn: binding(\.recursive))`＋ `Toggle("不詢問、忽略不存在的檔案（-f）", isOn: binding(\.force))`＋紅色小字「刪除後無法復原」（`Label("刪除後無法復原", systemImage: "exclamationmark.triangle")`，`.foregroundStyle(.red)`，`.font(.caption)`）。
- **rename**：`TextField("要找的文字，例如 .conf", text: binding(\.text))`、`TextField("換成，例如 .backup", text: binding(\.replacement))`、`Toggle("只換檔名結尾", isOn: binding(\.onlyAtEnd))`、`pathList("要改名的檔案，例如 *.conf", addTitle: "加入")`，最後次要顏色小字「需要伺服器有 rename 指令（Debian、Ubuntu 預設有；macOS 沒有）」。
- 拿掉上一步加的 `default:`，每一種都有自己的 case。

請輸出完整的 `PipelineEditorView.swift`，前一行寫 `// File: PipelineEditorView.swift`。
