請替 VisualTerminal 的「歷史紀錄」「重複執行」拼塊加上欄位與操作（第 16 章用）。**只修改這 2 個檔案**：`Block.swift`、`BlockCommand.swift`，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解）一律保持原樣。

核心已經有 `enum HistoryEvent: Equatable { case last, number(Int), prefix(String), containing(String) }`，`description` 是 `!!`、`!5`、`!e`、`!?42`。

## 一、Block.swift
1. `let id: UUID` 改成 `private(set) var id: UUID`。
2. 在 `var nounsetOn = true …` 的下一行新增：
```swift
var historyLimited = true          // 歷史紀錄：只列出最近幾個（history 10，數量用原本的 count）；false 是全部
var repeatMode: RepeatMode = .last
var repeatNumber = 1
var repeatText = ""                // 重複執行：開頭或包含的文字
```
3. 在 `init(kind:)` 的後面新增：
```swift
/// 內容相同、id 不同的拼塊（把舊指令的拼塊放回拼塊區時用）
func copied() -> Block {
    var copy = self
    copy.id = UUID()
    return copy
}
```
4. `directoryAction` 的 `case .unboundCheck:` 之後加 2 個分支：
   - `case .historyList:` `historyLimited` 是 false 時回傳 `.history(nil)`；是 true 時 `count` 小於 1 回傳 nil，否則回傳 `.history(count)`。
   - `case .historyRepeat:` 依 `repeatMode`：
     - `.last` → `.again(.last)`
     - `.number` → `repeatNumber` 小於 1 回傳 nil，否則 `.again(.number(repeatNumber))`
     - `.prefix`、`.containing` → `repeatText` 去掉前後空白；是空的或含有換行就回傳 nil，否則分別是 `.again(.prefix(文字))`、`.again(.containing(文字))`
5. `displayCommand` 的 `case .unboundCheck:` 之後加一個分支 `case .historyList, .historyRepeat:`，依 `directoryAction` 回傳：
   - `.history(nil)` → `"history"`
   - `.history(let n?)` → `"history " + String(n)`
   - `.again(let event)` → `event.description`
   - 其他 → nil

## 二、BlockCommand.swift
`switch` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」），把註解和 `default` 整段拿掉，並把 `case .embed, .unboundCheck:` 改成 `case .embed, .unboundCheck, .historyList, .historyRepeat:`（仍然回傳 nil）。其他都不改。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
