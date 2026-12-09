# 第 9 章 working with files（練習 9.9，15 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 9 章，解答見 9.10。題號照課本（3a～3d）。
- 執行方式：`.build/debug/vt-exercises 9 --trust`（測試伺服器 127.0.0.1:2222，Debian bookworm）
- 和課本一樣**接續操作**：第 4 題進入 `~/touched` 後，第 5～11 題都在那裡執行。
- 測試伺服器新增 `file`、`wget`、`rename`（perl 版），並在容器內提供 `http://localhost:8080/files/…` 下載：課本網址的 wolf.jpg 已經 404，而且測試不應依賴外部網站（檔案由 `testserver/make-files.swift` 產生）。

## 目前狀態：核心 15/15、拼塊 15/15（`vt-file-blocks`，見 [`evaluation/05-file-blocks.md`](../evaluation/05-file-blocks.md)）

「實際執行的操作」就是之後拼塊必須產生的指令。

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | 列出 /bin 裡的檔案 | `ls /bin` | `ls /bin` | ✅ |
| 2 | 顯示 /bin/cat、/etc/passwd、/usr/bin/passwd 的檔案類型<br><sub>新拼塊「檔案類型」（file），可放多個路徑</sub> | `file /bin/cat /etc/passwd /usr/bin/passwd` | `file /bin/cat /etc/passwd /usr/bin/passwd` | ✅ |
| 3a | 下載 wolf.jpg 與 LinuxFun.pdf<br><sub>新拼塊「下載」（wget）。課本網址的 wolf.jpg 已經 404，改從測試伺服器內的網站下載（同樣的路徑與檔名）</sub> | `wget http://linux-training.be/files/studentfiles/wolf.jpg ; wget http://linux-training.be/files/books/LinuxFun.pdf` | `wget http://localhost:8080/files/studentfiles/wolf.jpg`<br>`wget http://localhost:8080/files/books/LinuxFun.pdf` | ✅ |
| 3b | 顯示 wolf.jpg 與 LinuxFun.pdf 的檔案類型 | `file wolf.jpg LinuxFun.pdf` | `file wolf.jpg LinuxFun.pdf` | ✅ |
| 3c | 用 mv 把 wolf.jpg 改名成 wolf.pdf<br><sub>新拼塊「搬移／改名」（mv）</sub> | `mv wolf.jpg wolf.pdf` | `mv wolf.jpg wolf.pdf` | ✅ |
| 3d | 顯示 wolf.pdf 與 LinuxFun.pdf 的檔案類型<br><sub>重點：副檔名改了，file 仍判斷出 JPEG</sub> | `file wolf.pdf LinuxFun.pdf` | `file wolf.pdf LinuxFun.pdf` | ✅ |
| 4 | 建立 ~/touched 並進入 | `mkdir ~/touched ; cd ~/touched` | `mkdir ~/touched`<br>`cd ~/touched` | ✅ |
| 5 | 在 touched 裡建立 today.txt 與 yesterday.txt<br><sub>新拼塊「建立空檔／更新時間」（touch），可放多個檔名</sub> | `touch today.txt yesterday.txt` | `touch today.txt yesterday.txt` | ✅ |
| 6 | 把 yesterday.txt 的日期改成昨天<br><sub>拼塊用日期選擇器（預設昨天），App 算出 -t 的值；時間是伺服器的當地時間</sub> | `touch -t 200810251405 yesterday.txt (substitute 20081025 with yesterday)` | `touch -t 202612081004 yesterday.txt` | ✅ |
| 7 | 把 yesterday.txt 複製成 copy.yesterday.txt<br><sub>新拼塊「複製」（cp）</sub> | `cp yesterday.txt copy.yesterday.txt` | `cp yesterday.txt copy.yesterday.txt` | ✅ |
| 8 | 把 copy.yesterday.txt 改名成 kim | `mv copy.yesterday.txt kim` | `mv copy.yesterday.txt kim` | ✅ |
| 9 | 建立 ~/testbackup，把 ~/touched 的所有檔案複製進去<br><sub>課本的 cp -r ~/touched ~/testbackup/ 會變成 ~/testbackup/touched/…；題目要的是檔案直接放進去，所以用 ~/touched/*（萬用字元）</sub> | `mkdir ~/testbackup ; cp -r ~/touched ~/testbackup/` | `mkdir ~/testbackup`<br>`cp -r ~/touched/* ~/testbackup` | ✅ |
| 10 | 用一個指令刪除 ~/testbackup 和裡面所有檔案<br><sub>新拼塊「刪除」（rm，-r 連同目錄內容、-f 不詢問）：寫入拼塊，執行前確認</sub> | `rm -rf ~/testbackup` | `rm -rf ~/testbackup` | ✅ |
| 11 | 建立 ~/etcbackup，把 /etc 的所有 *.conf 複製進去。有包含 /etc 的子目錄嗎？<br><sub>答案：只複製 /etc 底下第一層的 *.conf，子目錄裡的不會。課本的 -r 在這裡沒有作用，所以省略</sub> | `cp -r /etc/*.conf ~/etcbackup` | `mkdir ~/etcbackup`<br>`cp /etc/*.conf ~/etcbackup` | ✅ |
| 12 | 用 rename 把所有 *.conf 改名成 *.backup<br><sub>課本的 's/conf/backup/' 只換第一個 conf：debconf.conf 會變成 debbackup.conf。改成只換結尾的 .conf。新拼塊「批次改名」（Debian 的 perl rename；macOS 沒有）</sub> | `rename 's/conf/backup/' *.conf` | `cd ~/etcbackup`<br>`rename 's/\.conf$/.backup/' *.conf` | ✅ |

## 和課本不同的地方

| 題 | 課本 | 這裡 | 原因 |
|---|---|---|---|
| 3a | linux-training.be | 測試伺服器內的網站 | 課本的 wolf.jpg 已經 404 |
| 6 | `touch -t 200810251405` | `touch -t <昨天>` | 題目要「昨天」；拼塊用日期選擇器，App 算出時間 |
| 9 | `cp -r ~/touched ~/testbackup/` | `cp -r ~/touched/* ~/testbackup` | 課本的寫法會多一層 `testbackup/touched/`，題目要檔案直接放進去 |
| 11 | `cp -r /etc/*.conf …` | `cp /etc/*.conf …` | `-r` 沒有作用；答案是「只複製 /etc 第一層」 |
| 12 | `rename 's/conf/backup/'` | `rename 's/\.conf$/.backup/'` | 課本的寫法會把 debconf.conf 改成 debbackup.conf |

## 拼塊需求

| 拼塊 | 指令 | 題 | 備註 |
|---|---|---|---|
| 檔案類型（新） | `file 路徑…` | 2、3b、3d | 可放多個路徑 |
| 下載（新，寫入） | `wget 網址` | 3a | 存到目前位置 |
| 搬移／改名（新，寫入） | `mv 來源 目的地` | 3c、8 | |
| 建立空檔／更新時間（新，寫入） | `touch [-t 時間] 檔名…` | 5、6 | 時間用日期選擇器（預設昨天） |
| 複製（新，寫入） | `cp [-r] 來源… 目的地` | 7、9、11 | 來源可用萬用字元（`ShellQuote.glob`） |
| 刪除（新，寫入） | `rm [-r] [-f] 路徑…` | 10 | 最危險的拼塊：確認對話框要特別標示 |
| 批次改名（新，寫入） | `rename 's/舊/新/' 檔案…` | 12 | 使用者只填「把 A 換成 B」，App 負責 regex 跳脫；macOS 沒有 rename |
| 建立目錄、切換目錄（已有） | `mkdir`、`cd` | 4、9、11、12 | |
