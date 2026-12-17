# 第 18 章 I/O redirection（練習 18.9，6 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 18 章，解答見 18.10（課本解答的題號從第 3 題起多 1）。
- 執行方式：`.build/debug/vt-exercises 18 --trust`（測試伺服器 127.0.0.1:2222）
- 在家目錄建立 `etc.txt`、`tailing.txt`、`tennis.txt`，結束時刪除；已經有同名檔案時不會開始。

## 目前狀態：核心 6/6、拼塊 6/6（`vt-redirect-blocks`，見 [`evaluation/13-redirect-blocks.md`](../evaluation/13-redirect-blocks.md)）

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | 開啟 noclobber（不覆蓋已經存在的檔案）。<br><sub>新拼塊「保護檔案」</sub> | `set -o noclobber`<br>`set -C` | `set -o noclobber` | ✅ |
| 2 | 把 ls /etc 存到同一個檔案兩次，確認 noclobber 有效。<br><sub>第二次應該失敗</sub> | `ls /etc > etc.txt`<br>`ls /etc > etc.txt (should not work)` | `ls /etc > etc.txt`<br>`ls /etc > etc.txt` | ✅ |
| 3 | 列出 shell 選項時，哪個字元代表 noclobber？<br><sub>答案是 C。「代入變數」現在也接受 $-</sub> | `echo $- (noclobber is visible as C)` | `echo "$-"` | ✅ |
| 4 | 關閉 noclobber。<br><sub>再看一次 $-，並確認又可以覆蓋</sub> | `set +o noclobber` | `set +o noclobber`<br>`echo "$-"`<br>`ls /etc > etc.txt` | ✅ |
| 5 | 開兩個終端機：一個用 tail -f 看 tailing.txt，另一個附加文字，確認看得到新增的內容。<br><sub>用「建立空檔」代替課本的 > tailing.txt</sub> | `> tailing.txt`<br>`tail -f tailing.txt`<br>`echo hello >> tailing.txt`<br>`echo world >> tailing.txt` | `touch tailing.txt`<br>`［第二個終端機］tail -f tailing.txt`<br>`echo hello >> tailing.txt`<br>`echo world >> tailing.txt`<br>`［第二個終端機］Ctrl-C` | ✅ |
| 6 | 用 cat 與 here document 建立有五個人名的檔案。<br><sub>「輸入文字」多行時會自動用 here document，結束記號是 EOF</sub> | `cat > tennis.txt << ace`<br>`Justine Henin`<br>`…`<br>`ace`<br>`cat tennis.txt` | `cat <<'EOF' > tennis.txt`<br>`Justine Henin`<br>`Venus Williams`<br>`Serena Williams`<br>`Martina Hingis`<br>`Kim Clijsters`<br>`EOF`<br>`cat tennis.txt` | ✅ |

## 這一章新增的功能

1. **保護檔案**（`ShellSession.setNoclobber`）：和 `set -x`、`set -u` 一樣由工作階段記住。`>` 與 `2>` 不會覆蓋已經存在的檔案；`>>`、`>|`、`/dev/null` 不受影響。zsh 另外開啟 `appendcreate`，`>>` 才能和 bash 一樣建立新檔案。
2. **錯誤訊息**：接在某個指令後面，只作用在那個指令。
   - 丟掉 `2> /dev/null`、存到檔案 `2>`／`2>>`（執行前會先確認）、併入輸出 `2>&1`。
   - 前一塊被刪掉或換成不能接的拼塊時，它也一起拿掉。
3. **存到檔案**的選項：強制覆蓋 `>|`、最後一個指令的錯誤訊息也存進去（`> 檔案 2>&1`）。
4. **讀取檔案**的新方式：從檔案輸入 `cat < 檔案`。
5. **代入變數**接受 `$-`（後面是空白或結尾時）。
6. 單元測試：`RedirectionTests`（bash 與 zsh）。

## 順序的差別（課本 18.3.2）

| 拼塊 | 指令 | 錯誤訊息 |
|---|---|---|
| 〔列出目錄〕〔存到檔案，錯誤也存〕 | `ls > dirlist 2>&1` | 存到檔案 |
| 〔列出目錄〕〔錯誤訊息：併入〕〔存到檔案〕 | `ls 2>&1 > dirlist` | 仍在畫面上 |

## 和課本不同的地方

| 題 | 課本 | 這裡 | 原因 |
|---|---|---|---|
| 3、4 | `echo $-` | `echo "$-"` | 「代入變數」一律用雙引號；第 4 題再看一次並確認可以覆蓋 |
| 5 | `> tailing.txt` | `touch tailing.txt` | 用「建立空檔」 |
| 6 | 結束記號 `ace` | 結束記號 `EOF` | App 自動選結束記號 |

沒有做：`<<<`（here string）、`> foo` 直接清空檔案、`&>`（用 `> 檔案 2>&1`，作用相同）、`3>&1` 交換輸出與錯誤。「刪除」後面不能接「錯誤訊息」（`rm -i` 的詢問也是錯誤輸出，會看不到），所以課本 18.4 的 `rm … 2>&1 | grep` 不能用拼塊做；「說明文件」也不能接（指令裡已經有管線）。

## 拼塊需求

| 拼塊 | 指令 | 題 | 備註 |
|---|---|---|---|
| 保護檔案（新） | `set -o noclobber`、`set +o noclobber` | 1、4 | 只能單獨使用 |
| 錯誤訊息（新） | `2> /dev/null`、`2> 檔案`、`2>&1` | — | 課本 18.3、18.4、18.7 的例子 |
