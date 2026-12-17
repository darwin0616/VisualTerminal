請替 VisualTerminal 的 3 種新拼塊加上參數畫面，並讓「輸入文字」可以代入變數（第 14 章）。**只修改 `BlockControls.swift`**，其他檔案都不要動，也不要輸出。沒有提到的畫面一律保持原樣。說明文字都用 `.font(.caption)`、`.foregroundStyle(.secondary)`。

## 一、`case .text`
1. 在 `TextEditor` 下面的說明文字之後、`let multiLine` 之前，加：
```swift
Toggle("代入變數（$USER 換成它的值）", isOn: binding(\.expandVariables))
```
2. `let multiLine = …` 改成 `let multiLine = !block.expandVariables && block.text.trimmingCharacters(in: .newlines).contains("\n")`。

## 二、拿掉暫時的 default
`controls` 的 `switch` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」）。把註解和 `default` 整段拿掉，換成下面 3 個分支。

### `case .variable`
- `Picker("操作", selection: binding(\.variableMode))`，選項是 `VariableMode.allCases`（顯示 `title`），`.pickerStyle(.segmented)`。
- `TextField("名稱，例如 answer", text: binding(\.variableName))`，`.textFieldStyle(.roundedBorder)`，`.accessibilityIdentifier("variableNameField")`。三種操作都顯示。
- `block.variableMode` 是 `.set` 時再顯示：
  - `TextField("值，例如 42", text: binding(\.variableValue))`，`.textFieldStyle(.roundedBorder)`，`.accessibilityIdentifier("variableValueField")`
  - `Toggle("代入變數（$LANG 換成它的值）", isOn: binding(\.expandVariables))`
  - `Toggle("同時匯出（export）：子 shell 與程式也看得到", isOn: binding(\.exportVariable))`
- 說明文字依操作不同：
  - `.set`：「設定後，這個分頁之後執行的指令都看得到（中斷連線後消失）。設定 PS1 會改變輸出紀錄的提示字元，例如 \t \u@\h \W$ 。」（Swift 字串裡的反斜線要寫成兩個 `\\`。）
  - `.export`：「讓已經設定的變數，在子 shell 與執行的程式裡也看得到。」
  - `.unset`：「移除之後，代入這個變數會得到空白。」
- `model.variables` 不是空的時候，最後顯示 `Text("目前的變數").font(.caption)`，以及每個變數一行 `Text(variable.definition)`（`.font(.system(.caption, design: .monospaced))`，`ForEach(model.variables, id: \.name)`）。

### `case .listVariables`
- `Picker("範圍", selection: binding(\.variableScope))`，選項是 `VariableScope.allCases`（顯示 `title`），`.pickerStyle(.segmented)`。
- 說明：「set 列出全部的變數；env 只列出已匯出的，也就是子 shell 與程式看得到的。後面可以接「搜尋」。」

### `case .childShell`
- 說明：「執行後，在輸出紀錄下方的輸入欄打指令，例如 echo $var2，按 Return 送出；「結束輸入（Ctrl-D）」離開。沒有匯出的變數在子 shell 裡看不到。」

請輸出完整的 `BlockControls.swift`，前一行寫 `// File: BlockControls.swift`。
