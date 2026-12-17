請讓 VisualTerminal 的拼塊可以選擇要不要展開萬用字元（第 17 章 file globbing 用）。**只修改這 2 個檔案**：`Block.swift`、`BlockCommand.swift`，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解）一律保持原樣。

核心已經有：
- `ShellQuote.glob(_:)`：`*`、`?`、`[0-9]` 不加引號，讓 shell 展開；`ShellQuote.path(_:)`：全部加引號，不展開。
- `ShellQuote.hasWildcard(_:) -> Bool`：有沒有萬用字元。
- `ShellQuote.globWords(_:) -> String`：用空白分開的每個字各自展開，例如 `file* *.txt`。

## 一、Block.swift
1. 在 `var repeatText = "" …` 的下一行新增：
```swift
var expandWildcards = true         // 路徑裡的 * ? [ ] 由 shell 展開；false 時當成一般字元（加引號）
var expandFiles = false            // 輸入文字：展開檔名（echo *），不加引號
```
2. 在 `var cleanedPaths` 的後面新增：
```swift
/// 這種拼塊的路徑可以用萬用字元
var usesWildcards: Bool {
    switch kind {
    case .readFile, .listDirectory, .fileType, .copy, .move, .remove, .rename, .byteDump: return true
    default: return false
    }
}

/// 路徑裡有沒有萬用字元（不管要不要展開）
var hasWildcardPath: Bool {
    usesWildcards && cleanedPaths.contains { ShellQuote.hasWildcard($0) }
}
```
3. `heredocTrailer` 的 `guard kind == .text, !expandVariables` 改成 `guard kind == .text, !expandVariables, !expandFiles`。

## 二、BlockCommand.swift
1. 在 `var command: String? { … }` 的下一行新增：
```swift
/// 一個路徑參數：要展開萬用字元時用 glob，否則全部加引號
private func pathArgument(_ p: String) -> String {
    expandWildcards ? ShellQuote.glob(p) : ShellQuote.path(p)
}
```
2. 把檔案裡**全部 8 處** `cleaned.map { ShellQuote.glob($0) }` 改成 `cleaned.map { pathArgument($0) }`（readFile、listDirectory、fileType、copy、move、remove、rename、byteDump）。`touchFile` 用的是 `ShellQuote.path`，不要改。
3. `case .text:`
   - `if expandVariables || !trimmed.contains("\n") {` 改成 `if expandVariables || expandFiles || !trimmed.contains("\n") {`
   - `let quoted = …` 那一行改成：`expandFiles` 是 true 時用 `ShellQuote.globWords(trimmed)`；否則照原本的寫法（`expandVariables` 時用 `expanding`，其他用 `quote`）。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
