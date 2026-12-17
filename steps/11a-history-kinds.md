請替 VisualTerminal 新增 2 種拼塊的**宣告**（第 16 章 shell history 用）。這一步**只修改這 2 個檔案**：`BlockKind.swift`、`BlockOptions.swift`。指令、規則、畫面之後的步驟再做（其他檔案的 `switch` 已經有暫時的 `default`）。其他檔案都不要動，也不要輸出。

原本的程式碼（8 個分類、43 種拼塊、所有屬性、所有選項）一律**保持原樣**，只加新的東西。

## 一、BlockKind.swift
新增 2 個 case（加在 `case embed, unboundCheck` 的下一行）：
```swift
case historyList, historyRepeat
```

| case | category | isSource | title | symbol | summary |
|---|---|---|---|---|---|
| `historyList` | `.shell` | false | 歷史紀錄 | `clock.arrow.circlepath` | 列出這個分頁執行過的指令（history） |
| `historyRepeat` | `.shell` | false | 重複執行 | `repeat` | 再執行一次舊的指令（!!、!編號、!開頭、搜尋） |

（`repeat` 是 Swift 的關鍵字，但這裡是字串 `"repeat"`，沒有問題。）

- `isSession` 再加上 `|| self == .historyList || self == .historyRepeat`。
- `isNavigation`、`isWrite`、`isSink`、`isTerminal`、`isConnector`、`acceptsEmbedded` 都是 false（原本的寫法已經會回傳 false，不用改）。

新增一個屬性（放在 `isSession` 的下面）：
```swift
/// 整個拼塊區只能有這一塊：不能用連接拼塊接其他指令，也不能在背景執行
var isAlone: Bool {
    switch self {
    case .terminalDevice, .traceExpansion, .unboundCheck, .directoryStack, .historyList, .historyRepeat: return true
    default: return false
    }
}
```

## 二、BlockOptions.swift
1. `DirectoryAction` 在 `case nounset(Bool) …` 的下一行新增：
```swift
case history(Int?)           // history（nil：全部）或 history 5
case again(HistoryEvent)     // 重複執行：!!、!55、!e、!?42
```
（`HistoryEvent` 在 `VisualTerminalCore` 裡，檔案已經有 `import VisualTerminalCore`。）

2. 在檔案最後新增 enum `RepeatMode`，寫法和檔案裡的 `AliasMode` 相同（`String, CaseIterable, Identifiable, Sendable`，有 `id` 與 `title`）：`last` → 上一個（!!）、`number` → 編號（!5）、`prefix` → 開頭是（!e）、`containing` → 包含（!?字）。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
