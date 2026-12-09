上一步你在 `Blocks.swift` 加上了檔案、文字與「存到檔案」拼塊，驗收全部通過。這一步做工作區的邏輯（畫面下一步再做）：
1. 修改 `WorkspaceModel.swift`：支援「存到檔案」與新的寫入判斷。
2. 新增 `WorkspaceTabs.swift`：**多個終端機分頁**。課本第 10 章要開兩個終端機：一個用 `tail -f` 持續追蹤檔案，另一個同時繼續執行指令。

其他檔案都不要動。

## 一、可以使用的 API（已完成，不要修改）
```swift
// Blocks.swift
kind.isSink                      // 只有 .saveToFile 是 true，只能放在最後
kind.isSource / isNavigation / isWrite / category
func pipelineIsWrite(_ blocks: [Block]) -> Bool   // 第一塊是寫入拼塊，或最後一塊是 saveToFile
func pipelineCommand(_:) / pipelineAction(_:) / pipelineDisplay(_:)
```

## 二、WorkspaceModel.swift 的修改
保留原本所有行為，只做下列修改：
1. 新增 `let id = UUID()` 與 `var title = "終端機 1"`（分頁標題，由 WorkspaceTabs 設定）。
2. `run()` 判斷「要先確認」的條件從「第一塊 `isWrite`」改成 `pipelineIsWrite(blocks)`；`pendingConfirmation` 一樣是 `pipelineCommand(blocks)`。
3. 新增
   ```swift
   /// 等待確認的是「刪除」：畫面要用更強烈的警告
   var pendingIsDestructive: Bool   // pendingConfirmation != nil 而且 blocks.first?.kind == .remove
   ```
4. `add(_:)` 的規則（以 `let block = Block(kind: kind)` 加入）：
   - `kind.isSink`（存到檔案）：管線是空的、第一塊是 `isNavigation`、或第一塊是 `isWrite` → 不加入（return）。最後一塊已經是 saveToFile → 換掉最後一塊。否則加在最後面。
   - `kind.isNavigation`，或 `kind.isWrite` 而且不是 sink → 整條換成只有這一塊（和原本相同）。
   - 其他資料來源（`isSource`）：和原本相同（第一塊是目錄操作或寫入拼塊 → 整條換掉；第一塊是資料來源 → 只換第一塊，保留後面；否則插在最前面）。
   - 過濾（`.filter` 類）：第一塊是目錄操作或寫入拼塊 → 不加入；最後一塊是 saveToFile → **插在它前面**；否則加在最後面。
5. `move(_:up:)`：目標位置必須 `>= 1`，而且小於 `blocks.count`；最後一塊是 saveToFile 時，目標位置還必須小於 `blocks.count - 1`（不能和存到檔案交換）。

## 三、新增 WorkspaceTabs.swift
```swift
import Foundation
import VisualTerminalCore

/// 工作區的終端機分頁。每個分頁是一個 WorkspaceModel：有自己的工作階段（目前位置）、拼塊與紀錄；
/// 所有分頁共用同一條連線，可以同時執行（例如分頁 2 的 tail -f 執行中，分頁 1 照常執行）。
@MainActor
@Observable
final class WorkspaceTabs {
    private(set) var tabs: [WorkspaceModel]
    var selectedID: UUID
    var selected: WorkspaceModel        // id == selectedID 的分頁；找不到時是第一個
    var anyRunning: Bool                // 任何一個分頁 isRunning

    init(connection: any CommandRunner) // 建立一個分頁，title「終端機 1」，並選取它（不呼叫 start）
    func startFirst() async             // await 第一個分頁的 start()
    /// 新增分頁：title 是「終端機 N」，N 從 2 開始遞增、關掉的號碼不重複使用；
    /// 先加到最後面並選取（畫面立刻看得到），再 await 它的 start()（新分頁從家目錄開始，和開新的終端機視窗一樣）。回傳新分頁。
    @discardableResult func addTab() async -> WorkspaceModel
    /// 關閉分頁：只剩一個分頁時不做任何事。正在執行就先 stop()。
    /// 關掉的是目前選取的分頁時，改選取同一個位置的分頁（如果它是最後一個，就選新的最後一個）。
    func close(_ id: UUID)
    func select(_ id: UUID)             // id 存在才切換
}
```
- 需要保存 `connection` 給之後新增的分頁使用（`private let connection: any CommandRunner`）。
- 編號用一個 `private var nextNumber = 2` 計數。

## 四、我會怎麼驗收
用程式建立 `WorkspaceTabs`（接上測試伺服器），用拼塊依序做完第 9 章 15 題與第 10 章 12 題。第 10 章第 10 題：分頁 1 寫入 tailing.txt → 新增分頁 2 執行 `tail -f`（持續執行中）→ 切回分頁 1 附加一行 → 檢查分頁 2 的紀錄即時出現兩行 → 停止分頁 2，伺服器上的 tail 也要結束。另外測試存到檔案的加入規則、上移下移、確認（含刪除的警告）、關閉與選取分頁。

請輸出完整的 `WorkspaceModel.swift` 與 `WorkspaceTabs.swift`，每個檔案前一行寫 `// File: 檔名.swift`。
