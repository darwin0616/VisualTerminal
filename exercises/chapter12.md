# 第 12 章 commands and arguments（練習 12.9，18 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 12 章，解答見 12.10。
- 執行方式：`.build/debug/vt-exercises 12 --trust`（測試伺服器 127.0.0.1:2222）
- 在家目錄執行；第 4、5、9 題建立再刪除 `testfile`（開始前已經有 `testfile` 就停止）。
- 測試伺服器不需要改動。

## 目前狀態：核心 19/19（第 7 題分成 7a、7b）、拼塊 19/19（`vt-shell-blocks`，見 [`evaluation/07-shell-blocks.md`](../evaluation/07-shell-blocks.md)）

「實際執行的操作」就是之後拼塊必須產生的指令。

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | 這一行（不算指令本身）有幾個參數？touch '/etc/cron/cron.allow' 'file 42.txt' "file 33.txt"<br><sub>新拼塊「拆解參數」：照原樣填入參數（引號由使用者自己寫），每個參數顯示成一行 [ ]，數行數就是參數個數。不真的執行 touch（一般使用者不能寫 /etc）</sub> | `（只有答案：三個）` | `printf '[%s]\n' '/etc/cron/cron.allow' 'file 42.txt' "file 33.txt"` | ✅ |
| 2 | tac 是 shell 的內建指令嗎？<br><sub>新拼塊「指令類型」：type</sub> | `type tac` | `type tac` | ✅ |
| 3 | rm 已經有別名了嗎？<br><sub>新拼塊「別名」：查詢。沒有這個別名時顯示 not found、結束碼 1，這就是答案</sub> | `alias rm` | `alias rm` | ✅ |
| 4 | 讀 rm 的說明文件，了解 -i 選項。建立一個檔案，再用 rm -i 刪除它。<br><sub>「刪除」拼塊加上 -i（逐一詢問）。rm 會問 remove regular empty file 'testfile'?，執行中在輸出紀錄下方輸入 y 回答</sub> | `man rm ; touch testfile ; rm -i testfile` | `MANPAGER=cat MANWIDTH=80 man rm \| col -bx`<br>`touch testfile`<br>`rm -i testfile［輸入 y⏎］` | ✅ |
| 5 | 執行 alias rm='rm -i'，再用測試檔案試試看。結果和預期相同嗎？<br><sub>「別名」拼塊：建立。之後一般的「刪除」（沒有勾 -i）也會詢問，因為 rm 被換成 rm -i</sub> | `alias rm='rm -i' ; touch testfile ; rm testfile（會要求確認）` | `alias rm='rm -i'`<br>`touch testfile`<br>`rm testfile［輸入 y⏎］` | ✅ |
| 6 | 列出目前所有的別名。<br><sub>「別名」拼塊：列出</sub> | `alias` | `alias` | ✅ |
| 7a | 建立名為 city 的別名，顯示你的家鄉。 | `alias city='echo Antwerp'` | `alias city='echo Antwerp'` | ✅ |
| 7b | 執行 city 看看別名有沒有效。<br><sub>「別名」拼塊：執行（從目前的別名中選一個）</sub> | `city（會顯示 Antwerp）` | `city` | ✅ |
| 8 | 執行 set -x，讓 shell 在執行每個指令前顯示展開的結果。<br><sub>新拼塊「顯示展開」：開／關。由工作階段記住，之後每個指令都有效</sub> | `set -x` | `set -x` | ✅ |
| 9 | 執行 city 和 rm 的別名，看看 set -x 的效果。<br><sub>+ 開頭的行是 set -x 的追蹤（印在 stderr），顯示別名展開後真正執行的指令</sub> | `city（顯示 + echo antwerp 再顯示 antwerp）` | `city`<br>`touch testfile`<br>`rm testfile［輸入 y⏎］` | ✅ |
| 10 | 執行 set +x，不再顯示展開的結果。 | `set +x` | `set +x`<br>`city` | ✅ |
| 11 | 移除 city 別名。<br><sub>「別名」拼塊：移除。移除後再執行 city 會顯示 command not found（結束碼 127）</sub> | `unalias city` | `unalias city`<br>`city` | ✅ |
| 12 | cat 和 passwd 指令在哪裡？<br><sub>「指令類型」拼塊：which，一次查兩個。Debian 12 的 /bin 是 /usr/bin 的捷徑，所以 cat 顯示 /usr/bin/cat</sub> | `which cat（大概是 /bin/cat）; which passwd（大概是 /usr/bin/passwd）` | `which cat passwd` | ✅ |
| 13 | 說明 echo 和 /bin/echo 的差別。<br><sub>「指令類型」拼塊：type -a 列出所有同名的指令（內建排第一，所以平常執行的是內建）；「輸入文字」拼塊加上「使用 /bin/echo 程式」</sub> | `（說明：echo 是 shell 內建，/bin/echo 是 /bin 裡的程式）` | `type -a echo`<br>`/bin/echo Hello` | ✅ |
| 14 | 說明 echo Hello 和 echo -n Hello 的差別。<br><sub>「輸入文字」拼塊加上「不換行（-n）」</sub> | `（說明：-n 不輸出結尾的換行）` | `echo Hello`<br>`echo -n Hello` | ✅ |
| 15 | 顯示 A B C，B 和 C 之間有兩個空白。<br><sub>「輸入文字」拼塊本來就加引號，空白會保留</sub> | `echo "A B  C"` | `echo 'A B  C'` | ✅ |
| 16 | （不用空白）顯示 4+4 =8 和 10+14 =24 兩行，等號要對齊。<br><sub>「輸入文字」拼塊加上「解讀 \t \n（-e）」：用 tab 對齊。課本用兩個 echo，這裡用 \n 一次顯示兩行</sub> | `echo -e "4+4\t=8" ; echo -e "10+14\t=24"` | `echo -e '4+4\t=8\n10+14\t=24'` | ✅ |
| 17 | 用 echo 顯示 ??\\（兩個問號、兩個反斜線）。<br><sub>「輸入文字」拼塊加單引號，反斜線照原樣顯示。課本的其他寫法用「拆解參數」比較：雙引號與不加引號時，\\ 才代表一個 \</sub> | `echo '??\\'（另有 -e、雙引號、不加引號的寫法）` | `echo '??\\'`<br>`printf '[%s]\n' '??\\' "??\\\\" ??\\\\` | ✅ |
| 18 | 用一個 echo 指令把三個字顯示在三行。<br><sub>「輸入文字」拼塊加上 -e</sub> | `echo -e "one \ntwo \nthree"` | `echo -e 'one\ntwo\nthree'` | ✅ |

## 這一章新增的核心功能

1. **別名與 `set -x`**：和「目前位置」相同的做法。SSH 的每個指令都是新的 shell，`alias`、`set -x` 執行完就失效，所以由 `ShellSession` 記住，每次執行時補在指令前面：
   ```
   cd -- /home/tester || exit 1
   shopt -s expand_aliases          ← 只有 bash：非互動的 bash 預設不展開別名
   alias rm='rm -i'
   alias city='echo Antwerp'
   set -x                           ← 放在最後，只追蹤使用者的指令
   city
   ```
   - 別名要在「下一行」才生效，所以有別名或 `set -x` 時改成多行；沒有時和以前完全相同（`cd -- … || exit 1; 指令`）。
   - zsh（這台 Mac）的 `zsh -c` 會先解析整段，同一段定義的別名不會生效，所以 zsh 改成 `eval 指令`。連線時用 `$ZSH_VERSION`／`$BASH_VERSION` 判斷 shell 種類（`ShellSession.shell`）。
   - `defineAlias`／`removeAlias` 先在伺服器上執行 `alias …`／`unalias …`，成功才記住或忘記；名稱只能用英文字母、數字和 `_ . + -`（不需要引號、不會被當成選項）。`setTrace` 只改狀態。
   - 切換目錄不經過這些設定（`set -x` 的追蹤不能混進 `pwd` 的結果）。
   - 中斷連線後設定就消失（和真的終端機關掉視窗相同）。
2. **鍵盤輸入**：`CommandRunner.run(_:input:)`。一般指令仍然立刻送 EOF；這個版本保持輸入開啟，`input` 的每段文字送到 stdin，`input` 結束時才送 EOF（像按 Ctrl-D）。SSH 寫入 channel；這台 Mac 用 Pipe，並設 `F_SETNOSIGPIPE`，指令先結束時寫入只會失敗，不會讓 app 收到 SIGPIPE。
3. **練習框架**：`.alias`、`.unalias`、`.trace`、`.runWithInput`（送出回答後送 EOF）。
4. 單元測試：`ShellAliasTests`（9 個，在這台 Mac 的 zsh 與 bash 實際展開別名、`set -x` 的追蹤、stdin 與指令先結束的情況）。

## 和課本不同的地方

| 題 | 課本 | 這裡 | 原因 |
|---|---|---|---|
| 1 | 只有答案 | `printf '[%s]\n' 參數…`，每個參數一行 | 讓 shell 實際拆給你看；不真的執行 touch（一般使用者不能寫 /etc） |
| 4、5、9 | 在終端機打 y | 執行中在輸出紀錄下方輸入 y | 「鍵盤輸入」 |
| 12 | `/bin/cat` | `/usr/bin/cat` | Debian 12 的 /bin 是 /usr/bin 的捷徑 |
| 13 | 只有說明 | `type -a echo`、`/bin/echo Hello` | 用指令類型看出內建排在前面 |
| 16 | 兩個 `echo -e` | 一個 `echo -e '4+4\t=8\n10+14\t=24'` | 「輸入文字」拼塊一次一個 |
| 17 | 五種寫法 | `echo '??\\'`，其他寫法用「拆解參數」比較 | 「輸入文字」拼塊一律加單引號 |
| 18 | `"one \ntwo \nthree"`（字尾有空白） | `'one\ntwo\nthree'` | 不需要空白 |

## 拼塊需求

| 拼塊 | 指令 | 題 | 備註 |
|---|---|---|---|
| 拆解參數（新） | `printf '[%s]\n' 原樣的參數` | 1、17 | 參數照使用者寫的送出（要讓 shell 處理引號）；含有 `` ` `` `$(` `;` `\|` `&` `<` `>` 或換行時不組指令（只能拆參數，不能執行別的指令） |
| 指令類型（新） | `type 名稱…`、`type -a 名稱…`、`which 名稱…` | 2、12、13 | |
| 別名（新） | 列出 `alias`、查詢 `alias 名稱`、建立 `alias 名稱='內容'`、移除 `unalias 名稱`、執行 `名稱` | 3、5、6、7、9、11 | 建立、移除由工作階段處理（像切換目錄）；執行從目前的別名中選 |
| 顯示展開（新） | `set -x`／`set +x` | 8、10 | 由工作階段處理 |
| 輸入文字（加選項） | `echo [-n] [-e] '文字'`、`/bin/echo …` | 13～18 | 不換行（-n）、解讀 \t \n（-e）、使用 /bin/echo 程式；只對單行文字 |
| 刪除（加選項） | `rm -i …` | 4 | 逐一詢問（-i），和強制（-f）互斥 |
| 鍵盤輸入（新功能） | — | 4、5、9 | 有「刪除」或執行別名的管線保持輸入開啟；執行中在輸出紀錄下方輸入回答 |
| 說明文件、建立空檔案、刪除 | 現有 | 4、5、9 | |
