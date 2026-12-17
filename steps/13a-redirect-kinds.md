請替 VisualTerminal 新增 2 種拼塊的**宣告**（第 18 章 I/O redirection 用）。這一步**只修改這 2 個檔案**：`BlockKind.swift`、`BlockOptions.swift`。指令、規則、畫面之後的步驟再做（其他檔案的 `switch` 已經有暫時的 `default`）。其他檔案都不要動，也不要輸出。

原本的程式碼（8 個分類、45 種拼塊、所有屬性、所有選項）一律**保持原樣**，只加新的東西。

## 一、BlockKind.swift
新增 2 個 case（加在 `case historyList, historyRepeat` 的下一行）：
```swift
case errorOutput, overwriteGuard
```

| case | category | isSource | title | symbol | summary |
|---|---|---|---|---|---|
| `errorOutput` | `.output` | false | 錯誤訊息 | `exclamationmark.bubble` | 前一個指令的錯誤訊息要丟掉、存檔或併入輸出（2>） |
| `overwriteGuard` | `.shell` | false | 保護檔案 | `lock.doc` | 存檔時不覆蓋已經存在的檔案（set -o noclobber） |

- `isSession` 再加上 `|| self == .overwriteGuard`。
- `isAlone` 的 true 那一行再加上 `.overwriteGuard`。
- `isWrite`、`isSink`、`isNavigation`、`isTerminal`、`isConnector`、`acceptsEmbedded` 對兩種都是 false（原本的寫法已經會回傳 false，不用改）。

新增一個屬性（放在 `acceptsEmbedded` 的下面）：
```swift
/// 後面可以接「錯誤訊息」。刪除不行（rm -i 的詢問也是錯誤輸出，會看不到）；說明文件不行（指令裡有管線，只會作用在 col）
var acceptsErrorOutput: Bool {
    if isSession || isTerminal || self == .remove || self == .manual { return false }
    return isSource || category == .filter
}
```

## 二、BlockOptions.swift
1. `ReadMode` 最後新增一個 case `redirect`，`title` 是 `從檔案輸入（cat <）`。
2. `DirectoryAction` 在 `case again(HistoryEvent) …` 的下一行新增：
```swift
case noclobber(Bool)         // true：set -o noclobber；false：set +o noclobber
```
3. 在檔案最後新增 enum `ErrorMode`，寫法和檔案裡的 `RepeatMode` 相同（`String, CaseIterable, Identifiable, Sendable`，有 `id` 與 `title`）：`discard` → 丟掉（2> /dev/null）、`file` → 存到檔案（2>）、`merge` → 併入輸出（2>&1）。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
