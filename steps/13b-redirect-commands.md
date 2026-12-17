請替 VisualTerminal 的「錯誤訊息」「保護檔案」「存到檔案」「讀取檔案」加上欄位與指令（第 18 章用）。**只修改這 2 個檔案**：`Block.swift`、`BlockCommand.swift`，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解）一律保持原樣。

## 一、Block.swift
1. 在 `var expandFiles = false …` 的下一行新增：
```swift
var errorMode: ErrorMode = .discard   // 錯誤訊息；存到檔案時用原本的 path 與 append
var includeErrors = false          // 存到檔案：錯誤訊息也存進去（2>&1）
var forceOverwrite = false         // 存到檔案：強制覆蓋受保護的檔案（>|）
var noclobberOn = true             // 保護檔案：true 是 set -o noclobber、false 是 set +o noclobber
```
2. `usesWildcards` 裡 `.readFile` 要排除「從檔案輸入」：在 `switch` 的最前面加 `case .readFile where readMode == .redirect: return false`，其他不變。
3. `directoryAction` 的 `case .unboundCheck: …` 之後加 `case .overwriteGuard: return .noclobber(noclobberOn)`。
4. `displayCommand` 的 `case .unboundCheck: …` 之後加 `case .overwriteGuard: return noclobberOn ? "set -o noclobber" : "set +o noclobber"`。

## 二、BlockCommand.swift
1. `case .readFile:` 裡，在 `guard !cleaned.isEmpty || argument != nil else { return nil }` 的下一行加：
```swift
if readMode == .redirect {
    // < 只能接一個檔案，而且不展開萬用字元
    guard cleaned.count == 1, argument == nil else { return nil }
    return "cat < " + ShellQuote.path(cleaned[0])
}
```
2. 同一個 case 的 `switch readMode` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」），把註解和 `default` 整段拿掉，換成 `case .redirect: return nil`。
3. `case .saveToFile:` 的 `return …` 那一行改成：
   - 符號：`append` 是 true 時 `">> "`；否則 `forceOverwrite` 是 true 時 `">| "`；否則 `"> "`。
   - 回傳 符號 + `ShellQuote.path(p)`；`includeErrors` 是 true 時最後再加 `" 2>&1"`。
4. 整個 `switch kind` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」），把註解和 `default` 整段拿掉，換成：
   - `case .errorOutput:` 依 `errorMode`：
     - `.discard` → `"2> /dev/null"`
     - `.merge` → `"2>&1"`
     - `.file` → `path` 去掉前後空白，是空的就回傳 nil；否則 `(append ? "2>> " : "2> ") + ShellQuote.path(路徑)`
   - `.overwriteGuard`：加進原本回傳 nil 的 `case .embed, .unboundCheck, .historyList, .historyRepeat:`。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
