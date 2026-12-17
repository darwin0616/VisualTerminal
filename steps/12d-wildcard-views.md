請讓 VisualTerminal 的確認畫面顯示符合的檔案，並讓「放回拼塊」的按鈕有文字（第 17 章用）。**只修改這 2 個檔案**：`WorkspaceView.swift`、`OutputLogView.swift`，其他檔案都不要動，也不要輸出。沒有提到的畫面一律保持原樣。

## 一、WorkspaceView.swift
`WorkspaceModel` 已經有 `pendingDetails: String?`（符合的檔案，多行文字；沒有時是 nil）。

`.alert` 的 `message:` 裡，`if let tabs, let pending = tabs.selected.pendingConfirmation { … }` 整段改成：
```swift
if let tabs, let pending = tabs.selected.pendingConfirmation {
    let details = tabs.selected.pendingDetails.map { "\n\n" + $0 } ?? ""
    if tabs.selected.pendingIsDestructive {
        Text("將在 \(tabs.selected.cwdDisplay) 執行：\n\(pending)\(details)\n\n刪除後無法復原。")
    } else {
        Text("將在 \(tabs.selected.cwdDisplay) 執行：\n\(pending)\(details)")
    }
}
```

## 二、OutputLogView.swift
`LogEntryView` 裡呼叫 `model.reuse(entry.id)` 的按鈕，`label:` 裡的 `Image(systemName: "arrow.up.square")` 改成 `Label("放回拼塊", systemImage: "arrow.up.square")`。其他（`.buttonStyle`、`.help`、`.accessibilityLabel`）不變。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
