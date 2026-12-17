請替 VisualTerminal 新增 7 種拼塊的**宣告**（第 20 章 basic Unix tools 用）。這一步**只修改這 2 個檔案**：`BlockKind.swift`、`BlockOptions.swift`。指令、規則、畫面之後的步驟再做（其他檔案的 `switch` 已經有暫時的 `default`）。其他檔案都不要動，也不要輸出。

原本的程式碼（8 個分類、53 種拼塊、所有屬性、所有選項）一律**保持原樣**，只加新的東西。

## 一、BlockKind.swift
新增 7 個 case（加在 `case cutColumns, …, networkInfo` 的下一行）：
```swift
case findFiles, locateFiles, updateIndex, compress, decompress, showDate, calendar
```

| case | category | isSource | isWrite | title | symbol | summary |
|---|---|---|---|---|---|---|
| `findFiles` | `.file` | true | false | 尋找檔案（find） | `doc.text.magnifyingglass` | 依名稱、類型、時間找檔案，可以對每個檔案執行動作 |
| `locateFiles` | `.file` | true | false | 快速尋找（locate） | `hare` | 用索引找檔案，很快，但找不到剛建立的檔案 |
| `updateIndex` | `.file` | true | true | 建立索引（updatedb） | `books.vertical` | 建立或更新「快速尋找」用的索引 |
| `compress` | `.file` | true | true | 壓縮 | `archivebox` | 壓縮檔案（gzip、bzip2） |
| `decompress` | `.file` | true | true | 解壓縮 | `shippingbox` | 還原壓縮過的檔案（gunzip、bunzip2） |
| `showDate` | `.source` | true | false | 日期時間（date） | `clock` | 顯示伺服器的日期與時間，可以指定格式 |
| `calendar` | `.source` | true | false | 月曆（cal） | `calendar` | 顯示某個月或某一年的月曆 |

其他屬性（`isSink`、`isNavigation`、`isTerminal`、`isSession`、`isAlone`、`isConnector`、`acceptsEmbedded`）對 7 種都是 false，原本的寫法已經會回傳 false，不用改。

## 二、BlockOptions.swift
1. `ReadMode` 加 2 個 case（加在最後，`redirect` 的後面）：`gzip`，title「gzip 壓縮檔（zcat）」；`bzip2`，title「bzip2 壓縮檔（bzcat）」。
2. 在檔案最後新增 6 個 enum，寫法和檔案裡的 `ErrorMode` 相同（`String, CaseIterable, Identifiable, Sendable`，有 `id` 與 `title`）：

| enum | case 與 title（依順序） |
|---|---|
| `FindType` | `any` 全部；`file` 檔案；`directory` 目錄；`link` 符號連結 |
| `FindTimeMode` | `any` 不限；`dates` 選日期；`files` 和檔案比較 |
| `FindAction` | `list` 只列出；`copy` 複製；`move` 移動或改名；`remove` 刪除 |
| `CompressTool` | `gzip` gzip（.gz）；`bzip2` bzip2（.bz2） |
| `DateMode` | `full` 完整；`ymd` 年/月/日；`seconds` Unix 秒數；`custom` 自訂格式；`convert` 換算秒數 |
| `CalendarMode` | `current` 這個月；`month` 指定月份；`year` 整年 |

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
