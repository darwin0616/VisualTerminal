請替 VisualTerminal 的 5 種新拼塊加上參數畫面（第 13 章）。**只修改 `BlockControls.swift`**，其他檔案都不要動，也不要輸出。原本的畫面一律保持原樣。

`controls` 的 `switch` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」，內容是 `default: EmptyView()`）。把註解和 `default` 整段拿掉，換成下面的分支。說明文字都用 `.font(.caption)`、`.foregroundStyle(.secondary)`。

- `case .wait`：一列 `HStack`：`Text("秒數")`、`TextField("秒數", text: intFieldBinding(\.seconds, range: 1...86400))`（`.textFieldStyle(.roundedBorder)`、`.frame(width: 90)`、`.accessibilityIdentifier("secondsField")`）、`Stepper("", value: binding(\.seconds), in: 1...86400).labelsHidden()`。下面說明：「暫停指定的秒數，沒有輸出。」
- `case .thenAlways`：說明「前一段結束後，不管成功或失敗，都執行下一段。」
- `case .thenSuccess`：說明「前一段成功（結束碼 0）才執行下一段。」
- `case .thenFailure`：說明「前一段失敗（結束碼不是 0）才執行下一段。」
- `case .background`：說明「不等這一行結束，可以馬上執行別的指令。輸出會留在紀錄裡，按那一筆的「停止」可以結束它。不能和「然後（;）」一起用。」（注意 Swift 字串裡的「」是全形引號，不需要跳脫。）

請輸出完整的 `BlockControls.swift`，前一行寫 `// File: BlockControls.swift`。
