【實機回饋】上一步的 WorkspaceView 編譯成功、邏輯也正確，但實際開啟 app 後發現一個介面問題，請修正。

## 問題
在 macOS 上，視窗內容會延伸到標題列底下。你把工具列做成 `VStack` 的第一列，結果：
- 「已連線：這台 Mac（…）」的文字和視窗左上角的紅黃綠按鈕、視窗標題「VisualTerminal」疊在一起，看不清楚。
- 「中斷連線」按鈕落在標題列的範圍內，用滑鼠點擊沒有反應（點擊被當成拖曳視窗），使用者無法中斷連線。

## 要求
- 只修改 `WorkspaceView.swift`，其他檔案不要動。
- 不要在內容區自己畫一條工具列；改用 macOS 視窗原生的工具列（SwiftUI 的 `.toolbar` 修飾器），讓狀態文字和「中斷連線」按鈕出現在視窗的標題列／工具列上，不會和紅黃綠按鈕重疊。
- 內容保持不變：圖示（本機 `desktopcomputer`、SSH `network`）＋「已連線：displayName」；「中斷連線」按鈕（有指令正在執行時先 `stop()`，再 `await session.disconnect()`），按鈕保留 `.accessibilityIdentifier("disconnectButton")`。
- 工作區（HSplitView）維持原樣。

請輸出完整的 `WorkspaceView.swift`，前一行寫 `// File: WorkspaceView.swift`。
