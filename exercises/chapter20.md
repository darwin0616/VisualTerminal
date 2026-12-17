# 第 20 章 basic Unix tools（練習 20.11，10 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 20 章，解答見 20.12。
- 執行方式：`.build/debug/vt-exercises 20 --trust`（測試伺服器 127.0.0.1:2222）
- 在家目錄建立 `data`、`backup`、`a.txt`、`b.txt`、`data_odf.txt`、`loctest.txt`、`loctest.db`、`one.htm`、`two.htm`，結束時刪除；已經有同名檔案時不會開始。
- 測試伺服器的 Dockerfile 加上 bzip2、ncal（cal）、plocate（locate、updatedb）。

## 目前狀態：核心 10/10、拼塊 10/10（`vt-tool-blocks`，見 [`evaluation/15-tool-blocks.md`](../evaluation/15-tool-blocks.md)）

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | 說明 find data -name "*.txt" 和 find data -name *.txt 的差別。<br><sub>新拼塊「尋找檔案」（find）。目前目錄有 a.txt 時只找得到 a.txt；再多一個 b.txt 就變成語法錯誤</sub> | `加引號時 shell 不處理，由 find 比對；不加引號時，目前目錄有符合的檔案就會先被 shell 展開，結果不同或語法錯誤。` | `find data -name '*.txt'`<br>`find data -name *.txt`<br>`touch b.txt`<br>`find data -name *.txt` | ✅ |
| 2 | 說明 find data -name "*.odf" 和 find data/*.odf 的差別。 | `第一個找出 data 與所有子目錄裡的 .odf；第二個只有 data 這一層，而且會列出名稱是 *.odf 的目錄裡面的所有檔案。檔案太多時，第二個會超過指令長度的上限。` | `find data -name '*.odf' > data_odf.txt`<br>`cat data_odf.txt`<br>`find data/*.odf > data_odf.txt`<br>`cat data_odf.txt` | ✅ |
| 3 | 找出 2010 年 1 月 30 日之後的檔案。<br><sub>直接選日期（-newermt，比較修改時間），不用先建立標記檔</sub> | `touch -t 201001302359 marker_date`<br>`find . -type f -newer marker_date`<br>`另一種：find . -type f -newerat "20100130 23:59:59"` | `find data -type f -newermt '2010-01-30 23:59'` | ✅ |
| 4 | 找出 2009 年 9 月的 *.odf 檔案。<br><sub>兩種都做：課本的標記檔，以及直接選日期</sub> | `touch -t 200908312359 marker_start`<br>`touch -t 200910010000 marker_end`<br>`find . -type f -name "*.odf" -newer marker_start ! -newer marker_end` | `touch -t 200908312359 data/marker_start`<br>`touch -t 200910010000 data/marker_end`<br>`find data -type f -name '*.odf' -newer data/marker_start ! -newer data/marker_end`<br>`find data -type f -name '*.odf' -newermt '2009-08-31 23:59' ! -newermt '2009-10-01 00:00'` | ✅ |
| 5 | 計算 /etc 與所有子目錄裡有幾個 *.conf 檔案。<br><sub>用「錯誤訊息」丟掉沒有權限的訊息（課本 20.1 的建議）</sub> | `find /etc -type f -name '*.conf' \| wc -l` | `find /etc -type f -name '*.conf' 2> /dev/null \| wc -l` | ✅ |
| 6 | cp -r data/*.odf backup/ 和 find data -name "*.odf" -exec cp {} backup/ \; 為什麼要用第二個？<br><sub>其實不完全相同：find 也會找子目錄（多了 d.odf、sept.odf）。加上 -type f 是因為 cp 沒有 -r 不能複製目錄</sub> | `檔案太多時，第一個會超過指令長度的上限。` | `cp -r data/*.odf backup/`<br>`ls backup`<br>`find data -type f -name '*.odf' -exec cp {} backup/ \;`<br>`ls backup` | ✅ |
| 7 | 建立 loctest.txt，用 locate 找得到嗎？為什麼？要怎麼讓 locate 找到？<br><sub>新拼塊「快速尋找」（locate）、「建立索引」（updatedb）。更新系統索引要 root，這裡建立自己的索引檔</sub> | `找不到，因為還不在索引裡。用 updatedb 更新索引。` | `touch loctest.txt`<br>`locate -- loctest.txt`<br>`updatedb -l 0 -o loctest.db -U ~`<br>`locate -d loctest.db -- loctest.txt` | ✅ |
| 8 | 用 find 和 -exec 把所有 .htm 改名成 .html。 | `find . -name '*.htm' -exec mv {} {}l \;` | `find . -name '*.htm'`<br>`find . -name '*.htm' -exec mv {} {}l \;`<br>`find . -name '*.htm*'` | ✅ |
| 9 | 顯示日期，再用 YYYY/MM/DD 格式顯示。<br><sub>新拼塊「日期時間」（date）</sub> | `date +%Y/%m/%d` | `date`<br>`date +%Y/%m/%d` | ✅ |
| 10 | 顯示月曆，再顯示 1582 年與 1752 年，有什麼特別的地方？<br><sub>新拼塊「月曆」（cal）。1752 年 9 月少了 3～13 日（英國改曆）；1582 年看不出來，因為 cal 預設用英國的時間</sub> | `cal 1582（各國改用格里曆的時間不同）` | `cal`<br>`cal 1582`<br>`cal 1752`<br>`cal 9 1752` | ✅ |

## 這一章新增的功能

| 拼塊 | 指令 | 題 |
|---|---|---|
| 尋找檔案（新） | `find`：名稱、類型、修改時間；`-exec`／`-ok` 複製、移動、刪除 | 1～6、8 |
| 快速尋找（新） | `locate`、`-i`、`-d 索引檔` | 7 |
| 建立索引（新） | `updatedb`、`updatedb -l 0 -o 索引檔 -U 目錄` | 7 |
| 壓縮、解壓縮（新） | `gzip`、`bzip2`、`gunzip`、`bunzip2`、`-k` | — |
| 日期時間（新） | `date`、`+格式`、`+%s`、`-d @秒數` | 9 |
| 月曆（新） | `cal`、`cal 1752`、`cal 9 1752` | 10 |
| 讀取檔案 | 加上 `zcat`、`bzcat` | — |

`find` 有動作時，確認之前先用相同條件加 `-print0` 列出檔案（核心 `ShellSession.found`）。沒有 `{}` 的目的地一律加上 `/`，目錄不存在時會失敗，不會讓檔案互相覆蓋。

## 和課本不同的地方

| 題 | 課本 | 這裡 | 原因 |
|---|---|---|---|
| 全部 | `/data`、`/backup` | 家目錄的 `data`、`backup` | 一般使用者不能在 `/` 建立目錄 |
| 3 | 標記檔或 `-newerat` | `-newermt` | 比較修改時間；`-newerat` 比較的是存取時間 |
| 5 | `find … \| wc -l` | 加上 `2> /dev/null` | 丟掉沒有權限的訊息（20.1 的建議） |
| 6 | `-name "*.odf"` | 加上 `-type f` | `cp` 沒有 `-r` 不能複製目錄；另外 find 會找子目錄，兩個指令其實不完全相同 |
| 7 | `updatedb`（root） | 自己的索引檔 | 一般使用者不能更新系統索引 |

沒有做：`time`（要放在整條管線的最前面，會動到共用規則，練習題也用不到）、`zmore`／`bzmore`（輸出紀錄本身就能捲動）。
