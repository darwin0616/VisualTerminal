請替 VisualTerminal 的過濾拼塊加上欄位與指令（第 19 章用）。**只修改這 2 個檔案**：`Block.swift`、`BlockCommand.swift`，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解）一律保持原樣。

核心已經有 `ShellQuote.isColumnList(_:) -> Bool`（`1,3`、`2-7`、`3-` 是 true）。

## 一、Block.swift
在 `var noclobberOn = true …` 的下一行新增：
```swift
var contextMode: ContextMode = .none   // 搜尋：一起顯示前後幾行
var contextLines = 1
var replaceAll = true              // 取代：true 換掉每一個，false 只換每一行的第一個
var countMode: CountMode = .lines
var sortColumn = 0                 // 排序：從第幾欄開始比較（-k），0 是整行
var uniqueMode: UniqueMode = .sorted
var cutByCharacter = false         // 取出欄位：true 依字元位置（-c），false 依分隔字元（-d -f）
var delimiter = ":"                // 分隔字元；空的是 Tab
var columnList = "1"               // 例如 1,3 或 2-7
var translateMode: TranslateMode = .replace   // 轉換字元：用原本的 text 與 replacement
var compareMode: CompareMode = .onlyInput     // 比較清單：檔案用原本的 path
var networkTool: NetworkTool = .ifconfig
```

## 二、BlockCommand.swift
1. `case .search:`：`cmd += useRegex ? " -E" : " -F"` 的下一行加：`contextMode` 不是 `.none` 時，`contextLines` 小於 1 回傳 nil，否則 `after` 加 `" -A\(contextLines)"`、`before` 加 `" -B\(contextLines)"`、`both` 加 `" -C\(contextLines)"`。
2. `case .replace:`：`"/g"` 改成 `(replaceAll ? "/g" : "/")`。
3. `case .countLines:` 依 `countMode` 回傳：`lines` → `wc -l`、`words` → `wc -w`、`bytes` → `wc -c`、`all` → `wc`。
4. `case .sort:` 在 `return cmd` 之前加 `if sortColumn >= 1 { cmd += " -k\(sortColumn)" }`。
5. `case .unique:` 依 `uniqueMode` 回傳：`sorted` → `sort -u`、`adjacent` → `uniq`、`counted` → `uniq -c`。
6. 整個 `switch kind` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」），把註解和 `default` 整段拿掉，換成：

### `case .cutColumns:`
- `let list = columnList.trimmingCharacters(in: .whitespaces)`，`ShellQuote.isColumnList(list)` 是 false 時回傳 nil。
- `cutByCharacter` 是 true：回傳 `"cut -c" + list`。
- 否則：`delimiter` 是空的 → `"cut -f" + list`；`delimiter` 剛好一個 ASCII 字元（`delimiter.count == 1 && delimiter.first!.isASCII`，而且不是換行）→ `"cut -d" + ShellQuote.quote(delimiter) + " -f" + list`；其他 → nil。（**不要**去掉 `delimiter` 的空白，空白也是有效的分隔字元。）

### `case .translate:`
`text` 與 `replacement` **不要**去掉空白。`text` 是空的就回傳 nil。
- `let from = (text.hasPrefix("-") ? "-- " : "") + ShellQuote.quote(text)`
- `.replace`：`replacement` 是空的回傳 nil，否則 `"tr " + from + " " + ShellQuote.quote(replacement)`
- `.delete`：`"tr -d " + from`
- `.keep`：`"tr -cd " + from`
- `.squeeze`：`"tr -s " + from`

### `case .compareLines:`
- `path` 去掉前後空白，是空的回傳 nil。
- 選項：`all` 沒有選項、`common` → `" -12"`、`onlyInput` → `" -23"`、`onlyFile` → `" -13"`。
- 回傳 `"comm" + 選項 + " - " + ShellQuote.path(路徑)`；路徑以 `-` 開頭時，`" - "` 改成 `" -- - "`。

### `case .tee:`
- `path` 去掉前後空白，是空的回傳 nil。
- 回傳 `"tee" + (append ? " -a" : "") + (路徑以 - 開頭 ? " --" : "") + " " + ShellQuote.path(路徑)`。

### `case .onlineUsers:` 回傳 `"who"`。
### `case .networkInfo:` `ifconfig` → `"/sbin/ifconfig"`、`ip` → `"ip addr"`。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
