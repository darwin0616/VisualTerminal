請讓 VisualTerminal 的工作區支援「內嵌 $( )」與「檢查變數（set -u）」（第 15 章）。**只修改 `WorkspaceModel.swift`**，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解）一律保持原樣。

核心已經有 `ShellSession.setNounset(_ on: Bool)` 與 `ShellSession.nounset: Bool`。

## 1. 檢查變數
1. 在 `var trace = false` 的下一行新增 `var nounset = false`。
2. `executeDirectoryAction` 的 `switch action` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」），把註解和 `default` 整段拿掉，換成 `case .nounset(let on):`：呼叫 `shell.setNounset(on)`，再用 `setOutput(…, exitCode: 0, to: entryID)` 顯示 `on ? "之後使用不存在的變數時會顯示錯誤（unbound variable）\n" : "不存在的變數會代入空白\n"`。
3. 同一個方法最後更新 `trace = shell.trace` 的地方，同時更新 `nounset = shell.nounset`。

## 2. 加入拼塊的規則（`add(_:)`）
1. 「檢查變數」（`.unboundCheck`）的規則和「顯示展開」（`.traceExpansion`）完全相同：`add(_:)` 裡每一個用到 `.traceExpansion` 的判斷（共 4 處）都要一起加上 `.unboundCheck`。
2. 「內嵌」（`kind == .embed`）在 `if kind.isConnector {` 的分支裡多一個檢查：`blocks` 裡有 `.childShell` 時直接 `return`（不加入）。
3. 在算出 `before`、`after` 之後加一個檢查：`before` 的最後一塊是 `.embed` 時，只有 `kind.acceptsEmbedded`、`kind.category == .filter` 或 `kind.isSink` 的拼塊可以加入，其他的直接 `return`（不改變 `blocks`）。

請輸出完整的 `WorkspaceModel.swift`，前一行寫 `// File: WorkspaceModel.swift`（檔案內容裡不要再重複這一行）。
