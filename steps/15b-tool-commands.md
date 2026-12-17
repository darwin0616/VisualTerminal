請替 VisualTerminal 新增 7 種拼塊的欄位與指令（第 20 章用）。**只修改這 2 個檔案**：`Block.swift`、`BlockCommand.swift`，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解）一律保持原樣。

核心已經有：
- `ShellQuote.quote(_:)`、`ShellQuote.path(_:)`、`ShellQuote.glob(_:)`（原本就在用）
- `ShellQuote.placeholder(_:) -> String`：`find -exec` 的參數，`{}` 不加引號

## 一、Block.swift
1. 在 `var networkTool: NetworkTool = .ifconfig` 的下一行新增：
```swift
var findType: FindType = .any
var expandPattern = false          // 尋找檔案：名稱（用原本的 text）不加引號，讓 shell 先展開
var findTimeMode: FindTimeMode = .any
var useStart = true                // 尋找檔案：比 startTime 新
var startTime: Date = Date().addingTimeInterval(-7 * 86_400)
var useEnd = false                 // 尋找檔案：不比 endTime 新
var endTime: Date = Date()
var newerFile = ""                 // 尋找檔案：比這個檔案新
var olderFile = ""                 // 尋找檔案：不比這個檔案新
var findAction: FindAction = .list // 目的地用原本的 path
var askEach = false                // 尋找檔案：每個檔案都先詢問（-ok）
var indexFile = ""                 // 快速尋找、建立索引：自己的索引檔；空的是系統索引
var compressTool: CompressTool = .gzip
var keepOriginal = false           // 壓縮、解壓縮：保留原本的檔案（-k）
var dateMode: DateMode = .full     // 自訂格式用原本的 text
var unixSeconds = "2000000000"     // 日期時間：要換算的秒數
var calendarMode: CalendarMode = .current
var calendarMonth = 1
var calendarYear = Calendar.current.component(.year, from: Date())
```
2. `init` 的最後加：`if kind == .findFiles || kind == .locateFiles { self.ignoreCase = false }`
3. `usesWildcards` 回傳 true 的那一行，加上 `.findFiles, .compress, .decompress`。
4. 在 `usesWildcards` 的前面新增 4 個屬性：
```swift
/// 「尋找檔案」會對找到的檔案執行動作
var findChangesFiles: Bool { kind == .findFiles && findAction != .list }

/// 會改動檔案，畫面上要顯示標籤
var changesFiles: Bool { kind.writesFile || findChangesFiles }

/// 會刪除檔案
var deletesFiles: Bool { kind == .remove || (kind == .findFiles && findAction == .remove) }

/// 執行時會對每個檔案詢問 y 或 n（find -ok）
var asksEachFile: Bool { findChangesFiles && askEach }
```

## 二、BlockCommand.swift
### 1. `case .readFile:`
裡面的 `switch readMode` 加上 `case .gzip: cmd = "zcat"` 與 `case .bzip2: cmd = "bzcat"`。那裡也有一個「【Claude 暫時】」的 `default: return nil`，連同註解一起拿掉。

### 2. 在 `extension Block` 裡新增 2 個函式
```swift
/// find 的起點與條件，不包含動作；沒填完是 nil
private var findBase: String?
/// 先列出「尋找檔案」會改動哪些檔案（不執行動作）；其他情況是 nil
var findListCommand: String?
```
`findBase` 依序組成：
1. `"find "` 加上起點：`cleanedPaths`，空的就當成 `["."]`；每一個如果以 `-` 開頭，前面加 `./`；每一個都經過 `pathArgument(_:)`；用一個空白連接。
2. `findType`：`file` → `" -type f"`、`directory` → `" -type d"`、`link` → `" -type l"`、`any` 不加。
3. 名稱 `let name = text.trimmingCharacters(in: .whitespaces)`，不是空的才加：`(ignoreCase ? " -iname " : " -name ")` 加上 `expandPattern ? ShellQuote.glob(name) : ShellQuote.quote(name)`。
4. `findTimeMode`：
   - `any`：不加。
   - `dates`：`useStart` 和 `useEnd` 都是 false 就回傳 nil。`useStart` 加 `" -newermt "`，`useEnd` 加 `" ! -newermt "`，後面都接 `ShellQuote.quote(日期文字)`。日期文字用 `DateFormatter`，`locale` 是 `Locale(identifier: "en_US_POSIX")`，`dateFormat` 是 `"yyyy-MM-dd HH:mm"`。先 useStart 再 useEnd。
   - `files`：`newerFile`、`olderFile` 去掉前後空白，都是空的就回傳 nil。不是空的分別加 `" -newer " + ShellQuote.path(…)`、`" ! -newer " + ShellQuote.path(…)`。

`findListCommand`：`findChangesFiles` 是 false 或 `command` 是 nil 時回傳 nil；否則 `findBase` 加 `" -print0"`。

### 3. 最後一個 `switch kind` 的暫時分支
整個 `switch kind` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」），把註解和 `default` 整段拿掉，換成：

#### `case .findFiles:`
- `findBase` 是 nil 就回傳 nil。`findAction` 是 `list` 時直接回傳 `findBase`。
- `let verb = askEach ? " -ok " : " -exec "`
- `remove`：`base + verb + "rm {} \\;"`
- `copy`、`move`：目的地是 `path` 去掉前後空白，是空的回傳 nil；以 `-` 開頭時前面加 `./`；**如果不包含 `{}`，而且不是以 `/` 結尾，最後加 `/`**（這樣目錄不存在時會失敗，不會把所有檔案蓋成同一個）。回傳 `base + verb + "cp {} "（copy）或 "mv {} "（move）+ ShellQuote.placeholder(目的地) + " \\;"`。
- 指令最後是空白、反斜線、分號，例如 `find . -name '*.htm' -exec mv {} {}l \;`。Swift 字串裡反斜線要寫成 `\\`。

#### `case .locateFiles:`
`text` 去掉前後空白，是空的回傳 nil。`"locate"` + (ignoreCase ? `" -i"` : `""`) + (`indexFile` 去掉前後空白不是空的 ? `" -d " + ShellQuote.path(索引檔)` : `""`) + `" -- "` + `ShellQuote.quote(文字)`。

#### `case .updateIndex:`
`indexFile` 去掉前後空白，是空的回傳 `"updatedb"`。否則 `source` 去掉前後空白（空的就用 `"~"`），回傳 `"updatedb -l 0 -o " + ShellQuote.path(索引檔) + " -U " + ShellQuote.path(起點)`。

#### `case .compress, .decompress:`
`cleanedPaths` 是空的回傳 nil。指令名稱：壓縮 → `gzip` 或 `bzip2`；解壓縮 → `gunzip` 或 `bunzip2`（依 `compressTool`）。`keepOriginal` 加 `" -k"`。任何一個路徑以 `-` 開頭時加 `" --"`。最後加空白與用一個空白連接的路徑，每一個都經過 `pathArgument(_:)`。

#### `case .showDate:`
- `full` → `"date"`；`ymd` → `"date +%Y/%m/%d"`；`seconds` → `"date +%s"`。
- `custom`：`text` 是空的或包含換行回傳 nil，否則 `"date " + ShellQuote.quote("+" + text)`。
- `convert`：`unixSeconds` 去掉前後空白，`Int(…)` 是 nil 就回傳 nil，否則 `"date -d @" + String(數字)`。

#### `case .calendar:`
- `current` → `"cal"`。
- `calendarYear` 不在 1...9999 回傳 nil。`year` → `"cal " + String(calendarYear)`。
- `month`：`calendarMonth` 不在 1...12 回傳 nil，否則 `"cal " + String(calendarMonth) + " " + String(calendarYear)`。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
