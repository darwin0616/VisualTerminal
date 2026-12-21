請替 VisualTerminal 的搜尋、取代、批次改名、重複執行加上正規表示式的選項，並完成新拼塊「修改檔案內容」（`BlockKind.editFile`）的指令（第 21 章用）。**只修改這 2 個檔案**：`Block.swift`、`BlockCommand.swift`，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解）一律保持原樣。

核心已經有（不用自己寫）：
- `RegexScript.substitution(_ pattern: String, _ replacement: String, flags: String) -> String?`：組成 `s/正規表示式/取代/旗標`，自動選分隔字元；不能組成時是 nil
- `HistoryEvent.substitute(HistoryEvent, String, String)`：`!l:s/1/3`
- `HistoryEvent.isValidSubstitution(_ old: String, _ new: String) -> Bool`

## 一、Block.swift
1. 在 `var calendarYear = …` 的下一行新增：
```swift
var regexSyntax: RegexSyntax = .extended   // 搜尋（使用正規表示式時）、取代、修改檔案內容（replaceRegex 時）
var wholeWord = false              // 搜尋：只找完整的單字（-w）
var replaceRegex = false           // 取代、修改檔案內容、批次改名：「找」是正規表示式，「換成」可以用 & 與 \1
var replaceIgnoreCase = false      // 取代、修改檔案內容（I）、批次改名（i）：不分大小寫
var renameAll = false              // 批次改名：每一個都換（g）
var renamePreview = false          // 批次改名：只顯示會怎麼改，不改名（-n）
var substituteOn = false           // 重複執行：取代文字（:s/舊/新）
var substituteOld = ""
var substituteNew = ""
```
2. `usesWildcards` 回傳 true 的那一行，最後加上 `.editFile`。
3. `directoryAction` 的 `case .historyRepeat:`：原本 `switch repeatMode` 算出的事件先存成 `let base: HistoryEvent`（原本回傳 nil 的情況照樣回傳 nil）。然後：`substituteOn` 是 false 時回傳 `.again(base)`；是 true 時，`HistoryEvent.isValidSubstitution(substituteOld, substituteNew)` 是 false 就回傳 nil，否則回傳 `.again(.substitute(base, substituteOld, substituteNew))`。

## 二、BlockCommand.swift
### 1. `case .search:`
`cmd += useRegex ? " -E" : " -F"` 改成：先 `if wholeWord { cmd += " -w" }`；再 `useRegex` 是 true 時依 `regexSyntax` 加 `" -G"`（basic）、`" -E"`（extended）、`" -P"`（perl），false 時加 `" -F"`。其他不變。

### 2. 新增屬性 `var sedArguments: String?`（放在 `extension Block` 裡）
`sed` 後面的參數，給「取代」與「修改檔案內容」共用：
- `text` 是空的回傳 nil。
- `let flags = (replaceAll ? "g" : "") + (replaceIgnoreCase ? "I" : "")`
- `replaceRegex` 是 true：`regexSyntax` 是 `.perl` 回傳 nil（sed 不支援）；`RegexScript.substitution(text, replacement, flags: flags)` 是 nil 就回傳 nil；否則回傳 `(regexSyntax == .extended ? "-E " : "") + ShellQuote.quote(script)`。
- `replaceRegex` 是 false：回傳 `ShellQuote.quote("s/" + escapeFind(text) + "/" + escapeReplacement(replacement) + "/" + flags)`（和原本 `case .replace:` 的寫法相同，只是旗標換成 `flags`）。

### 3. `case .replace:`
整段改成：`guard let args = sedArguments else { return nil }`，回傳 `"sed " + args`。

### 4. `case .rename:`
- 原本把 `text`、`replacement` 跳脫的程式碼保留，但只在 `replaceRegex` 是 false 時使用（`onlyAtEnd` 也只在這時有效）。
- `let flags = (renameAll ? "g" : "") + (replaceIgnoreCase ? "i" : "")`
- `replaceRegex` 是 true：`expr` 是 `RegexScript.substitution(text, replacement, flags: flags)`，nil 就回傳 nil。false：`expr` 是 `"s/" + find + "/" + repl + "/" + flags`。
- 指令是 `"rename" + (renamePreview ? " -n" : "") + " " + ShellQuote.quote(expr)`，後面的 `--` 與路徑照原本的寫法。

### 5. 最後一個 `switch kind` 的暫時分支
整個 `switch kind` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」），把註解和 `default` 整段拿掉，換成：
```swift
case .editFile:
```
`cleanedPaths` 是空的或 `sedArguments` 是 nil 時回傳 nil。指令是 `"sed -i " + 參數`，任何一個路徑以 `-` 開頭時加 `" --"`，最後加空白與用一個空白連接的路徑，每一個都經過 `pathArgument(_:)`。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
