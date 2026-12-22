VisualTerminal 的「執行 script」拼塊（`.runScript`）可以傳參數了：參數放在拼塊原本就有的 `paths` 清單。**只修改 `BlockControls.swift`**，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

在 `case .runScript:` 裡，選單「執行方式」（有 `.accessibilityIdentifier("scriptModePicker")` 的那個 Picker）的下一行、依執行方式顯示說明的 `switch block.scriptMode` 之前，加上：
```swift
            pathList("參數，例如 one、*.txt", addTitle: "加入參數")
            Text("參數依序是 $1、$2…；script 用 read 詢問時，可以在輸出紀錄下方輸入回答。")
                .font(.caption)
                .foregroundStyle(.secondary)
```
（`pathList` 原本就有，其他拼塊也在用。）

請輸出完整的 1 個檔案，前一行寫 `// File: BlockControls.swift`（檔案內容裡不要再重複這一行）。
