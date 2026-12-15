工作區已經可以把鍵盤輸入送給執行中的指令（`model.sendInput`、`model.endInput`）。這一步在**輸出紀錄**加上輸入回答的欄位。**只修改 `OutputLogView.swift`**，其他檔案都不要動，也不要輸出。

## 可以使用的 API（已完成，不要修改）
```swift
// WorkspaceModel
var acceptsInput: Bool              // 執行中的指令可以接收鍵盤輸入（例如 rm -i 正在詢問）
func sendInput(_ text: String)      // 送出一行（自動加換行），並記在輸出紀錄
func endInput()                     // 結束輸入（像按 Ctrl-D）
```

## 要改的地方：`LogEntryView`

1. 新增 2 個屬性：
```swift
@State private var answer = ""
@FocusState private var answerFocused: Bool
```

2. 在 `body` 最外層 `VStack` 的最後（原本顯示「執行中…／已停止／結束碼」的 `HStack` 的**下面**）加上：只有 `entry.running && model.acceptsInput` 時顯示的一列：
```swift
HStack(spacing: 6) {
    Text(">")
        .font(.system(.callout, design: .monospaced))
        .foregroundStyle(.green)
    TextField("輸入回答，例如 y，按 Return 送出", text: $answer)
        .textFieldStyle(.roundedBorder)
        .font(.system(.callout, design: .monospaced))
        .frame(maxWidth: 320)
        .focused($answerFocused)
        .onSubmit(sendAnswer)
        .accessibilityIdentifier("inputField")
    Button("送出", action: sendAnswer)
        .controlSize(.small)
    Button("結束輸入（Ctrl-D）") { model.endInput() }
        .controlSize(.small)
}
.onAppear { answerFocused = true }
```

3. 新增函式（放在 `body` 的下面）：
```swift
private func sendAnswer() {
    model.sendInput(answer)
    answer = ""
    answerFocused = true
}
```
（空白的回答也要送出：有些詢問直接按 Return 代表預設值。）

`OutputLogView` 本身、`promptText`、其他顯示都不要改。

請輸出完整的 `OutputLogView.swift`，前一行寫 `// File: OutputLogView.swift`。
