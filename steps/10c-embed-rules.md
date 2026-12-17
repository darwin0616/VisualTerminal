請替 VisualTerminal 的管線規則加上「內嵌 $( )」（第 15 章）。**只修改 `Pipeline.swift`**，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解）一律保持原樣。

## 背景
「內嵌 $( )」（`.embed`）也是連接拼塊，但組裝方式不同：它**左邊整段已經組好的指令**放進 `$( )`，當成右邊那一段第一塊的參數。例如：

- `[指令類型 which passwd] [內嵌] [列出目錄 -l]` → `ls -l $(which passwd)`
- `[切換目錄 /var] [然後] [列出目錄] [內嵌] [輸入文字，沒填]` → `echo $(cd /var ; ls)`
- `[變數 a=1] [然後] [輸入文字 $a] [內嵌] [輸入文字，沒填] [然後] [目前位置]` → `echo $(a=1 ; echo "$a") ; pwd`
- 可以多層：`[目前位置] [內嵌] [列出目錄] [內嵌] [輸入文字，沒填]` → `echo $(ls $(pwd))`

`Block` 已經有 `command(embedding: String?) -> String?`（把參數接在最後；不能接收參數的拼塊會回傳 nil），`command` 等於 `command(embedding: nil)`。

## 1. `segmentParts`
多一個參數：`segmentParts(_ blocks: [Block], embedding argument: String? = nil)`。`argument` 只給這一段的第一塊（`body[0]`）使用：函式裡所有取得 `body` 指令的地方，第一塊改用 `command(embedding: argument)`，其他塊仍用 `command`。`argument` 是 nil 時結果和原本完全相同。

## 2. `lineParts`
兩段以上的部分改成一段一段依序組合（一段的情況不變）。維護兩個變數：`head`（目前組好的整行）與 `trailer`（目前的多行文字）。對每一段 `i`：

1. 這一段的連接拼塊是 `.embed`（只會發生在 `i >= 1`）：
   - `trailer` 不是空字串 → 回傳 nil（多行文字不能放進 `$( )`）。
   - 左邊的任何一段（`segments[0..<i]`）有「子 shell」（`.childShell`）→ 回傳 nil。
   - 用 `segmentParts(segment.blocks, embedding: "$(" + head + ")")` 組這一段；是 nil 就回傳 nil。
   - `head` **換成**這一段的 head，`trailer` 換成這一段的 trailer。
2. 其他情況（第一段，或 `;` `&&` `||`）：照原本的規則取得這一段的 head 與 trailer（單獨一塊「切換目錄」用 `displayCommand`；有「終端機裝置」回傳 nil；其他用 `segmentParts`）。第一段直接放進 `head`；之後的段接上 `" " + 符號 + " " + 這一段的 head`，`trailer` 也接在後面。

最後回傳 `(head, trailer)`。背景執行的檢查、空的段回傳 nil 等其他規則都不變。

## 3. `pipelineVariableNames`
內嵌的子 shell 裡設定的變數不會留下來，所以只看**最後一個 `.embed` 之後**的拼塊；沒有 `.embed` 時看全部（和原本相同）。註解加上這個說明。

請輸出完整的 `Pipeline.swift`，前一行寫 `// File: Pipeline.swift`（檔案內容裡不要再重複這一行）。
