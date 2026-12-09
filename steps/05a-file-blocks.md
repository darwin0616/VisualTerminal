請替 VisualTerminal 加上「檔案」與「文字」類的拼塊，並擴充「讀取檔案」與「列出目錄」。這一步**只修改 `Blocks.swift`**（拼塊資料與指令組裝；只用 Foundation 與 VisualTerminalCore，不可 import SwiftUI）。畫面之後再做。

唯一的例外：`PipelineEditorView.swift` 裡依 `block.kind` 顯示參數的 `switch` 新增種類後會編譯失敗。請在那個 `switch` 的最後加上一行
`default: Text(block.kind.summary).foregroundStyle(.secondary)`，並把 `.readFile` 的參數畫面裡 `TextField("檔案路徑（例如 ~/logs/app.log）", text: binding(\.path))` 改成 `text: pathsBinding(0)`（檔案裡已有的輔助函式）。其他地方完全不要改。

驗收標準是 Linux 課本 *Linux Fundamentals* 第 9 章（15 題）與第 10 章（12 題）的練習，我會用程式**逐字比對**你組出的指令。

## 一、核心的 API（已寫好，不要自己實作）
```swift
// 模組 VisualTerminalCore
ShellQuote.quote("a b")          // → 'a b'（只含安全字元時不加引號）
ShellQuote.path("~/a b")         // → ~/'a b'（保留開頭的 ~）
ShellQuote.glob("/etc/*.conf")   // → /etc/*.conf（* 與 ? 不加引號讓 shell 展開，其他和 path 相同）
ShellQuote.glob("~/my dir/*")    // → ~/'my dir/'*
// 多行文字當成指令的輸入（here document）
let h = ShellQuote.heredoc("One\nTwo")   // h.redirect == "<<'EOF'"，h.trailer == "\nOne\nTwo\nEOF"
// 用法："cat " + h.redirect + " > f.txt" + h.trailer   →  cat <<'EOF' > f.txt⏎One⏎Two⏎EOF
```

## 二、BlockCategory 改成 6 類（依這個順序）
| case | title |
|---|---|
| `source` | 資料來源 |
| `filter` | 過濾與處理 |
| `output` | 輸出 |
| `file` | 檔案 |
| `directory` | 目錄 |
| `help` | 說明 |

## 三、BlockKind 新增 9 種（加在原本 17 種的後面，原本的順序不要改）
| case | title | symbol（SF Symbols） | summary | category | isSource | isWrite |
|---|---|---|---|---|---|---|
| `text` | 輸入文字 | `character.cursor.ibeam` | 自己輸入一行或多行文字 | source | ✓ | |
| `saveToFile` | 存到檔案 | `square.and.arrow.down` | 把前面的結果存成檔案（覆蓋或附加） | output | | ✓ |
| `fileType` | 檔案類型 | `doc.questionmark` | 判斷檔案的真正類型（不看副檔名） | file | ✓ | |
| `download` | 下載 | `arrow.down.circle` | 從網址下載檔案到目前位置 | file | ✓ | ✓ |
| `touchFile` | 建立空檔／更新時間 | `doc.badge.plus` | 建立空檔案，或修改檔案的時間 | file | ✓ | ✓ |
| `copy` | 複製 | `doc.on.doc` | 複製檔案或目錄 | file | ✓ | ✓ |
| `move` | 搬移／改名 | `arrow.right.doc.on.clipboard` | 搬移或改名檔案 | file | ✓ | ✓ |
| `remove` | 刪除 | `trash` | 刪除檔案或目錄（無法復原） | file | ✓ | ✓ |
| `rename` | 批次改名 | `pencil.and.list.clipboard` | 把多個檔名中的文字換掉 | file | ✓ | ✓ |

再新增一個屬性：
```swift
var isSink: Bool   // 只有 saveToFile 是 true：只能放在管線最後
```
原本 17 種的 category、isSource、isNavigation、isWrite 都不變。

## 四、新的 enum
```swift
enum ReadMode: String, CaseIterable, Identifiable, Sendable {
    case all, reverse, head, tail, follow, strings, pager
    // title：全部內容（cat）、倒過來（tac）、前幾行（head）、後幾行（tail）、持續追蹤（tail -f）、可讀字串（strings）、分頁（more）
}
enum ListSort: String, CaseIterable, Identifiable, Sendable {
    case name, size, time
    // title：名稱、大小、修改時間
}
```

## 五、Block 新增欄位（原本的欄位都保留）
```swift
var readMode: ReadMode = .all
var listSort: ListSort = .name
var append = false          // 存到檔案：true ＝ 附加（>>），false ＝ 覆蓋（>）
var url = ""                // 下載
var setTime = false         // 建立空檔／更新時間：是否指定時間
var time: Date = Date().addingTimeInterval(-86_400)   // 預設昨天的這個時刻
var recursive = false       // 複製、刪除的 -r
var force = false           // 刪除的 -f
var onlyAtEnd = true        // 批次改名：只換檔名結尾的文字
```
另外，**讀取檔案改用 `paths`（可放多個檔案），不再使用 `path`**。

## 六、指令組裝規則（我會逐字比對）
以下「清理後的 paths」＝每個元素去掉頭尾空白（`.whitespaces`）後，去掉空字串。「需要 `--`」＝清理後的路徑中**任何一個**以 `-` 開頭時，在選項與路徑之間加上 ` --`。

1. **readFile**（擴充）：清理後的 paths 是空的 → nil。指令名稱依 readMode：
   `all` → `cat`、`reverse` → `tac`、`head` → `head -n \(count)`、`tail` → `tail -n \(count)`、`follow` → `tail -f`、`strings` → `strings`、`pager` → `more`。
   head、tail 時 `count < 1` → nil。後面接（需要時的 ` --`）＋每個路徑用 `ShellQuote.glob`，以一個空白分隔。
   例：`cat ~/'a b.log'`、`head -n 12 /etc/services`、`tail -n 1 /etc/passwd`、`tail -f tailing.txt`、`cat /etc/passwd tmp.txt`、`cat -- -x`。
   注意：新增 readFile 的 Block 時 count 預設維持 10（只有 containerLogs 是 100）。
2. **listDirectory**（擴充）：選項字母依序是 `a`（showAll）、`l`（longFormat）、`h`（humanSizes）、`r`（reverse）、`S`（listSort == .size）或 `t`（listSort == .time），全部合成一個 `-…`。路徑改用 `ShellQuote.glob`（沒有萬用字元時結果和原本的 `ShellQuote.path` 相同）。其他規則不變。
   例：`ls -lrS /etc`、`ls -al ~`、`ls -lt`。
3. **text**：把 `text` 結尾的所有 `\n` 去掉後：空字串 → nil；不含 `\n`（一行）→ `echo ` + `ShellQuote.quote(那一行)`；含 `\n`（多行）→ `cat ` + `ShellQuote.heredoc(去掉結尾換行後的文字).redirect`。
   多行時 here document 的內容要放在**整條指令的最後**，所以另外提供：
   ```swift
   var heredocTrailer: String?   // text 且多行時 = ShellQuote.heredoc(同上).trailer；其他情況 nil
   ```
   例：`echo 'this is the first line'`、`cat <<'EOF'`。
4. **saveToFile**：`path` 去頭尾空白後空的 → nil；否則 `append ? ">> " : "> "` ＋ `ShellQuote.path(路徑)`。例：`> count.txt`、`>> tailing.txt`。
5. **fileType**：`file` ＋（` --`）＋ paths 用 `ShellQuote.glob`。清理後空的 → nil。例：`file /bin/cat /etc/passwd /usr/bin/passwd`。
6. **download**：`url` 去頭尾空白；不是以 `http://`、`https://` 或 `ftp://` 開頭 → nil；否則 `wget ` ＋ `ShellQuote.quote(url)`。例：`wget http://localhost:8080/files/studentfiles/wolf.jpg`。
7. **touchFile**：paths 是檔名（可多個），用 `ShellQuote.path`；清理後空的 → nil。`setTime` 時加 ` -t ` ＋ 時間，時間格式是 `yyyyMMddHHmm`（DateFormatter，`locale = en_US_POSIX`，時區用預設的本機時區）。順序：`touch`、`-t 時間`、` --`、檔名。
   例：`touch today.txt yesterday.txt`、`touch -t 202612081405 yesterday.txt`。
8. **copy**：來源是清理後的 paths（`ShellQuote.glob`），目的地是 `path` 去頭尾空白（`ShellQuote.path`）。來源空的或目的地空的 → nil。順序：`cp`、`recursive` 時 ` -r`、（來源或目的地任何一個以 `-` 開頭時 ` --`）、來源、目的地。
   例：`cp yesterday.txt copy.yesterday.txt`、`cp -r ~/touched/* ~/testbackup`、`cp /etc/*.conf ~/etcbackup`。
9. **move**：和 copy 相同但指令是 `mv`，沒有 -r。例：`mv wolf.jpg wolf.pdf`。
10. **remove**：paths 用 `ShellQuote.glob`，清理後空的 → nil。選項：recursive 與 force 都是 true → ` -rf`；只有 recursive → ` -r`；只有 force → ` -f`。再接（` --`）與路徑。例：`rm -rf ~/testbackup`、`rm old.txt`。
11. **rename**（Debian 的 perl rename）：`text` 是要找的文字、`replacement` 是新的文字（可以是空字串）、paths 是要改名的檔案（`ShellQuote.glob`）。`text` 是空字串或清理後的 paths 是空的 → nil。
    - 找的文字：`\ / . * + ? ( ) [ ] { } ^ $ |` 每個字元前面加 `\`；`onlyAtEnd` 時最後加 `$`。
    - 新的文字：`\ / $ @ &` 每個字元前面加 `\`。
    - 運算式 `s/找/新/`，用 `ShellQuote.quote` 包起來。指令：`rename ` ＋ 運算式 ＋（` --`）＋ 路徑。
    - 例：text `.conf`、replacement `.backup`、onlyAtEnd、paths `["*.conf"]` → `rename 's/\.conf$/.backup/' *.conf`。
12. 原本 17 種的 command、directoryAction、displayCommand 都不變（listDirectory 只多了第 2 點的 r、S、t 與 glob；readFile 改成第 1 點）。

## 七、管線
1. `pipelineCommand(_:)` 改成：
   - 空的 → nil。有 saveToFile 但不在最後一個 → nil。
   - 如果最後一塊是 saveToFile：它前面的部分（body）不能是空的，body 的第一塊必須是 `isSource` 而且**不是** `isWrite`。
   - body（或沒有 saveToFile 時的整條）：第一塊必須是 `isSource`；第一塊 `isWrite` 時 body 只能有這一塊；否則後面每一塊都必須是 `.filter` 類。（和原本相同）
   - 任何一塊的 command 是 nil → nil。
   - 組合：body 的指令用 ` | ` 連接；有 saveToFile 時再接一個空白與它的指令；最後如果第一塊有 `heredocTrailer`，接在**最後面**。
   - 例：`cat count.txt > catcnt.txt`、`echo 'This is another line' >> tailing.txt`、`cat <<'EOF' > count.txt⏎One⏎Two⏎Three⏎Four⏎Five⏎EOF`、`cat /var/log/a.log | grep -i -F -- error > errors.txt`。
2. 新增：
   ```swift
   /// 這條管線會修改伺服器上的檔案（要先確認）：第一塊是寫入拼塊，或最後一塊是 saveToFile
   func pipelineIsWrite(_ blocks: [Block]) -> Bool
   ```
3. `pipelineAction`、`pipelineDisplay` 不變。

請輸出完整的 `Blocks.swift` 與 `PipelineEditorView.swift`，每個檔案前一行寫 `// File: 檔名.swift`。
