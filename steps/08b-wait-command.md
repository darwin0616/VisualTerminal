請替 VisualTerminal 的「等待（sleep）」拼塊加上欄位與指令（第 13 章用）。**只修改這 2 個檔案**：`Block.swift`、`BlockCommand.swift`，其他檔案都不要動，也不要輸出。原本的程式碼一律保持原樣。

## 一、Block.swift
在 `var traceOn = true …` 的下一行新增一個欄位：
```swift
var seconds = 5                    // 等待（sleep）的秒數
```
其他都不改。

## 二、BlockCommand.swift
`command` 的 `switch kind` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」）：
```swift
// 【Claude 暫時】08a 新增拼塊後先讓專案能編譯，08b 拿掉
default:
    return nil
```
把註解和 `default` 整段拿掉，換成：
- `case .wait`：`seconds` 小於 1 時回傳 nil，否則回傳 `"sleep " + String(seconds)`，例如 `sleep 6`。
- `case .thenAlways, .thenSuccess, .thenFailure, .background`：回傳 nil（這些拼塊本身沒有指令，由 Pipeline.swift 組進整行）。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`。
