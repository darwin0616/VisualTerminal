# 第 10 章 working with file contents（練習 10.7，12 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 10 章，解答見 10.8。
- 執行方式：`.build/debug/vt-exercises 10 --trust`（測試伺服器 127.0.0.1:2222）
- 全部在家目錄執行。測試伺服器新增 `/etc/services`（netbase）與 `strings`（binutils）。

## 目前狀態：核心 12/12、拼塊 12/12（`vt-file-blocks`，見 [`evaluation/05-file-blocks.md`](../evaluation/05-file-blocks.md)）

「實際執行的操作」就是之後拼塊必須產生的指令。

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | 顯示 /etc/services 的前 12 行<br><sub>「讀取檔案」要能直接取前幾行（head 檔名），不必先 cat 再接過濾；用 -n 12（課本的 -12 是舊寫法，macOS 也通用 -n）</sub> | `head -12 /etc/services` | `head -n 12 /etc/services` | ✅ |
| 2 | 顯示 /etc/passwd 的最後一行 | `tail -1 /etc/passwd` | `tail -n 1 /etc/passwd` | ✅ |
| 3 | 用 cat 建立 count.txt，內容是 One～Five 五行<br><sub>App 沒有互動輸入：拼塊「輸入文字」讓使用者先打好內容，用 here document（課本 10.3.3）送給 cat；再接「存到檔案」</sub> | `cat > count.txt  （輸入 5 行後按 Ctrl-d）` | `cat <<'EOF' > count.txt`<br>`One`<br>`Two`<br>`Three`<br>`Four`<br>`Five`<br>`EOF` | ✅ |
| 4 | 用 cp 把它備份成 cnt.txt | `cp count.txt cnt.txt` | `cp count.txt cnt.txt` | ✅ |
| 5 | 用 cat 把它備份成 catcnt.txt<br><sub>新拼塊「存到檔案」（> 覆蓋、>> 附加）：接在任何輸出後面，寫入拼塊，執行前確認</sub> | `cat count.txt > catcnt.txt` | `cat count.txt > catcnt.txt` | ✅ |
| 6 | 倒過來顯示 catcnt.txt（最後一行在最前面） | `tac catcnt.txt` | `tac catcnt.txt` | ✅ |
| 7 | 用 more 顯示 /etc/services<br><sub>沒有終端機畫面時 more 不分頁，一次輸出全部，最前面多一段 :::::: 檔名 ::::::（util-linux 的行為）。App 的輸出紀錄本身可以捲動，相當於 more／less</sub> | `more /etc/services` | `more /etc/services` | ✅ |
| 8 | 顯示 /usr/bin/passwd 裡可讀的字串 | `strings /usr/bin/passwd` | `strings /usr/bin/passwd` | ✅ |
| 9 | 用 ls 找出 /etc 裡最大的檔案<br><sub>「列出目錄」要加排序選項：依大小（-S）、反向（-r）；最大的在最後一行</sub> | `ls -lrS /etc` | `ls -lrS /etc` | ✅ |
| 10 | 開兩個終端機：第一個寫入 tailing.txt，第二個 tail -f 持續追蹤，再附加一行，確認第二個即時顯示，最後 Ctrl-C<br><sub>需要「同時執行兩條指令」：第二個終端機（或背景執行）＋停止按鈕。停止後伺服器上的 tail 也要結束</sub> | `echo this is the first line > tailing.txt ; tail -f tailing.txt（第二個終端機）; echo This is another line >> tailing.txt ; Ctrl-C` | `echo 'this is the first line' > tailing.txt`<br>`［第二個終端機］tail -f tailing.txt`<br>`echo 'This is another line' >> tailing.txt`<br>`［第二個終端機］Ctrl-C` | ✅ |
| 11 | 用 cat 讓 tailing.txt 變成「原本的內容＋/etc/passwd」 | `cat /etc/passwd >> tailing.txt` | `cat /etc/passwd >> tailing.txt` | ✅ |
| 12 | 用 cat 讓 tailing.txt 變成「/etc/passwd＋原本的內容」<br><sub>「讀取檔案」要能放多個檔案（cat 串接）</sub> | `mv tailing.txt tmp.txt ; cat /etc/passwd tmp.txt > tailing.txt` | `mv tailing.txt tmp.txt`<br>`cat /etc/passwd tmp.txt > tailing.txt` | ✅ |

## 這一章找到的核心問題（已修正）

1. **SSH 指令沒有收到「輸入結束」**：`more` 會一直等鍵盤輸入而卡住（`cat` 沒給檔名也一樣）。這台 Mac（`LocalShell`）原本就把輸入接到 `/dev/null`；SSH 現在在送出指令後立刻送 EOF，兩邊行為相同。
2. **按「停止」沒有真的停掉伺服器上的指令**：原本只關閉 SSH channel，`tail -f` 會留在伺服器上，直到下次有輸出才因 SIGPIPE 結束。現在先送 Ctrl-C（SSH 的 INT 訊號）再關閉；第 10 題會檢查停止 1 秒後伺服器上已經沒有 `tail`。

## 和課本不同的地方

| 題 | 課本 | 這裡 | 原因 |
|---|---|---|---|
| 1、2 | `head -12`、`tail -1` | `head -n 12`、`tail -n 1` | `-12` 是舊寫法；`-n` 在 Linux 與 macOS 都能用 |
| 3 | `cat > count.txt` 再打字、按 Ctrl-d | `cat <<'EOF' > count.txt` … `EOF` | App 沒有互動輸入：先打好內容，用 here document（課本 10.3.3）送出；`ShellQuote.heredoc` 保證內容原樣寫入 |
| 7 | `more` 一頁一頁看 | 一次輸出全部 | 沒有終端機畫面時 more 不分頁（開頭多一段 `::::::` 檔名）；App 的輸出紀錄本身可以捲動 |
| 10 | 開兩個終端機視窗 | 「第二個終端機」執行 `tail -f`，第一個繼續寫入，最後停止 | App 需要能**同時執行兩條指令**（見下方） |

## 拼塊需求

| 拼塊 | 指令 | 題 | 備註 |
|---|---|---|---|
| 讀取檔案（擴充） | `cat`／`tac`／`head -n N`／`tail -n N`／`tail -f`／`strings`／`more` ＋ 多個檔案 | 1、2、5、6、7、8、10、12 | 加「讀取方式」選單與多個路徑 |
| 輸入文字（新，資料來源） | 一行：`echo '文字'`；多行：`cat <<'EOF'`…`EOF` | 3、10 | |
| 存到檔案（新，寫入） | `> 檔案`（覆蓋）／`>> 檔案`（附加） | 3、5、10、11、12 | 接在任何管線最後 |
| 列出目錄（擴充） | `ls -lrS` | 9 | 排序：名稱／大小 `-S`／時間 `-t`，反向 `-r` |
| 複製、搬移（第 9 章） | `cp`、`mv` | 4、12 | |
| 同時執行（工作區） | — | 10 | `tail -f` 執行中仍能執行下一條指令，各自可停止 |
