# 第 16 章 shell history（練習 16.12，9 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 16 章，解答見 16.13。
- 執行方式：`.build/debug/vt-exercises 16 --trust`（測試伺服器 127.0.0.1:2222）
- 不改動伺服器上的檔案，也不會產生 `~/.bash_history`。

## 目前狀態：核心 9/9、拼塊 9/9（`vt-history-blocks`，見 [`evaluation/11-history-blocks.md`](../evaluation/11-history-blocks.md)）

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | 執行 echo The answer to the meaning of life, the universe and everything is 42。 | `echo The answer to the meaning of life, the universe and everything is 42` | `echo 'The answer to the meaning of life, the universe and everything is 42'` | ✅ |
| 2 | 只用兩個字元重複上一個指令（有兩種寫法）。<br><sub>新拼塊「重複執行」：上一個（!!）、以文字開頭（!e）。會放回當時的拼塊再執行，寫入或刪除一樣會先確認</sub> | `!!`<br>`OR`<br>`!e` | `!!`<br>`!e` | ✅ |
| 3 | 顯示最近 5 個指令。<br><sub>新拼塊「歷史紀錄」。和 bash 相同：!! 記下的是展開後的指令，history 本身也算一筆</sub> | `history 5` | `history 5` | ✅ |
| 4 | 用第 3 題看到的編號，再執行一次第 1 題的 echo。<br><sub>「重複執行」：編號</sub> | `!55` | `!1` | ✅ |
| 5 | 目前的 shell 可以在記憶體保留幾個指令？<br><sub>這個變數只有互動的 shell 才有，App 會補上和登入時相同的值。測試伺服器的 ~/.bashrc 設定為 1000</sub> | `echo $HISTSIZE` | `echo "$HISTSIZE"` | ✅ |
| 6 | 離開 shell 時，這些指令存在哪裡？ | `echo $HISTFILE` | `echo "$HISTFILE"` | ✅ |
| 7 | 離開 shell 時，最多可以寫入幾個指令到歷史檔？ | `echo $HISTFILESIZE` | `echo "$HISTFILESIZE"` | ✅ |
| 8 | 讓目前的 shell 記住接下來的 5000 個指令。<br><sub>「變數」拼塊。App 的歷史紀錄也會跟著這個數字</sub> | `HISTSIZE=5000` | `HISTSIZE=5000`<br>`echo "$HISTSIZE"` | ✅ |
| 9 | 用同一個帳號開兩個以上的終端機。歷史紀錄什麼時候寫入歷史檔？<br><sub>離開 shell 時才寫入，所以同時開的終端機看不到彼此的紀錄。App 的每個分頁也各自一份，但不會寫入伺服器的檔案</sub> | `when you type exit` | `MANPAGER=cat MANWIDTH=80 man bash \| col -bx \| grep -F -- 'history enabled exits'` | ✅ |

## 這一章新增的功能

1. **歷史紀錄由 App 記住**（`CommandHistory`）：bash 的 `history` 只在互動的 shell 有效，而 SSH 的每個指令都是新的非互動 shell。
   - 每個分頁各自一份，只放在記憶體，中斷連線後消失，不寫入伺服器。
   - 編號、格式和 bash 相同；舊的被刪掉後編號不會重新計算；`!!` 記下的是展開後的指令。
   - 「清除紀錄」只清畫面，歷史還在（和終端機的 `clear` 相同）。
2. **重複執行**：把當時的拼塊放回拼塊區再執行，所以寫入與刪除一樣會先確認。找不到時顯示 event not found，不列入歷史。
3. **放回拼塊**：輸出紀錄每一筆的按鈕，只放回、不執行。
4. **`HISTSIZE`、`HISTFILE`、`HISTFILESIZE`**：指令用到時才向互動的 bash 問一次（`bash -ic`），得到和登入時相同的值。設定 `HISTSIZE` 後，App 保留的數量也跟著改。
5. 單元測試：`CommandHistoryTests`（4 個）。

## 和課本不同的地方

| 題 | 課本 | 這裡 | 原因 |
|---|---|---|---|
| 4 | `!55` | `!1` | 編號依實際的紀錄 |
| 5～7 | `echo $HISTSIZE` | `echo "$HISTSIZE"` | 「代入變數」一律用雙引號 |
| 9 | 只有說明 | 實際搜尋 bash 的說明文件 | |

沒有做：Ctrl-r 的逐字搜尋（用「包含」代替）、`!c:s/1/2` 取代後執行（可以放回拼塊再修改）、`HISTCONTROL` 的去除重複、Korn shell 的 `r`。

## 拼塊需求

| 拼塊 | 指令 | 題 | 備註 |
|---|---|---|---|
| 歷史紀錄（新） | `history`、`history 5` | 3 | 只能單獨使用 |
| 重複執行（新） | `!!`、`!5`、`!e`、`!?字` | 2、4 | 只能單獨使用 |
