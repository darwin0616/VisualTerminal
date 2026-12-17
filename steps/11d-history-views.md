請替 VisualTerminal 的「歷史紀錄」「重複執行」加上參數畫面，並在輸出紀錄加上「放回拼塊」按鈕（第 16 章）。**只修改這 2 個檔案**：`BlockControls.swift`、`OutputLogView.swift`，其他檔案都不要動，也不要輸出。沒有提到的畫面一律保持原樣。說明文字都用 `.font(.caption)`、`.foregroundStyle(.secondary)`。

## 一、BlockControls.swift
`controls` 的 `switch` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」）。把註解和 `default` 整段拿掉，換成下面 2 個分支。

### `case .historyList`
- `Toggle("只列出最近的指令", isOn: binding(\.historyLimited))`
- `block.historyLimited` 是 true 時：`Stepper("數量：\(block.count)", value: binding(\.count), in: 1...10000)`
- 說明：「列出這個分頁執行過的指令與編號。紀錄只放在 App 裡，中斷連線後消失，不會寫入伺服器的歷史檔。數量上限依 HISTSIZE 變數，沒有設定時是 1000。」

### `case .historyRepeat`
- `Picker("要重複的指令", selection: binding(\.repeatMode))`，選項是 `RepeatMode.allCases`（顯示 `title`），`.pickerStyle(.segmented)`。
- 依 `block.repeatMode`：
  - `.last`：不顯示欄位。
  - `.number`：一列 `HStack`：`Text("編號")`、`TextField("編號", text: intFieldBinding(\.repeatNumber, range: 1...1_000_000))`（`.textFieldStyle(.roundedBorder)`、`.frame(width: 90)`、`.accessibilityIdentifier("repeatNumberField")`）。
  - `.prefix`：`TextField("指令的開頭，例如 echo", text: binding(\.repeatText))`，`.textFieldStyle(.roundedBorder)`，`.accessibilityIdentifier("repeatTextField")`。
  - `.containing`：`TextField("指令裡包含的文字", text: binding(\.repeatText))`，樣式與 identifier 同上。
- 預覽：`if case .again(let event)? = block.directoryAction {`
  - `model.history.find(event)` 有找到：`Text("會執行：" + found.command)`（`.font(.system(.caption, design: .monospaced))`、`.lineLimit(2)`）
  - 沒有：`Text("找不到符合的指令")`（說明文字的樣式）
- 說明：「執行後，拼塊區會換成當時的拼塊；寫入或刪除的指令一樣會先確認。」

## 二、OutputLogView.swift（只改 `LogEntryView`）
顯示狀態的那一列 `HStack(spacing: 6) { if entry.running { … } else if … }`，在整個 `if … else` 的後面（仍在同一個 `HStack` 裡）加：
```swift
if !entry.running && !entry.blocks.isEmpty {
    Button {
        model.reuse(entry.id)
    } label: {
        Image(systemName: "arrow.up.square")
    }
    .buttonStyle(.borderless)
    .help("把這個指令的拼塊放回拼塊區")
    .accessibilityLabel("放回拼塊")
}
```

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
