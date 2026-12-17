# 第 13 章 control operators（練習 13.9，10 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 13 章，解答見 13.10。
- 執行方式：`.build/debug/vt-exercises 13 --trust`（測試伺服器 127.0.0.1:2222）
- 第 0 題是規則：「每一題都用一行指令完成」。
- 第 6 題在家目錄建立 `test42`、第 9 題建立再刪除 `file55`（開始前已經有同名的檔案就停止）。
- 測試伺服器不需要改動。

## 目前狀態：核心 10/10、拼塊 10/10（`vt-line-blocks`，見 [`evaluation/08-line-blocks.md`](../evaluation/08-line-blocks.md)）

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | 輸入 passwd 時，執行的是哪個檔案？<br><sub>「指令類型」拼塊：which</sub> | `which passwd` | `which passwd` | ✅ |
| 2 | 那是什麼類型的檔案？<br><sub>「檔案類型」拼塊。setuid 的意思是執行時暫時有檔案擁有者（root）的權限，才能改密碼檔</sub> | `file /usr/bin/passwd` | `file /usr/bin/passwd` | ✅ |
| 3 | 執行 pwd 兩次（用一行指令）。<br><sub>新的連接拼塊「然後（;）」：前一段結束後，不管成功或失敗都執行下一段</sub> | `pwd ; pwd` | `pwd ; pwd` | ✅ |
| 4 | cd /etc 沒有錯誤時，才執行 ls。<br><sub>新的連接拼塊「成功才（&&）」。整行由 shell 執行，cd 的效果會留下來：之後的目前位置是 /etc</sub> | `cd /etc && ls` | `cd /etc && ls` | ✅ |
| 5 | cd etc 失敗時，才執行 cd /etc。<br><sub>新的連接拼塊「失敗才（\|\|）」。先回家目錄（上一題已經在 /etc），家目錄沒有 etc，所以會失敗再切到 /etc</sub> | `cd etc \|\| cd /etc` | `cd`<br>`cd etc \|\| cd /etc` | ✅ |
| 6 | touch test42 成功時顯示 it worked，失敗時顯示 it failed。用一行指令，在家目錄和 /bin 各試一次。<br><sub>三種連接拼塊一起用。一般使用者不能寫 /bin，所以第二行顯示 Permission denied 和 it failed；整行的結束碼是最後一個 echo 的 0</sub> | `cd ; touch test42 && echo it worked \|\| echo it failed`<br>`cd /bin; touch test42 && echo it worked \|\| echo it failed` | `cd ; touch test42 && echo 'it worked' \|\| echo 'it failed'`<br>`cd /bin ; touch test42 && echo 'it worked' \|\| echo 'it failed'` | ✅ |
| 7 | 執行 sleep 6，這個指令做了什麼？<br><sub>新拼塊「等待（sleep）」：沒有輸出，6 秒後才結束</sub> | `（說明：暫停 6 秒）` | `sleep 6` | ✅ |
| 8 | 在背景執行 sleep 200（不等它結束）。<br><sub>新拼塊「背景執行（&）」。執行後馬上可以執行下一個指令（這裡用 pwd 確認）；背景的指令留在紀錄裡繼續跑，可以單獨停止</sub> | `sleep 200 &` | `sleep 200 &`<br>`pwd` | ✅ |
| 9 | 寫一行指令執行 rm file55：刪除成功顯示 success，有問題顯示 failed。<br><sub>先建立 file55，同一行執行兩次：第一次成功，第二次檔案已經不在，顯示 failed</sub> | `rm file55 && echo success \|\| echo failed` | `cd`<br>`touch file55`<br>`rm file55 && echo success \|\| echo failed`<br>`rm file55 && echo success \|\| echo failed` | ✅ |
| 10 | 用 echo 顯示 "Hello World with strange' characters \ * [ } ~ \\ ."（包括所有引號）。<br><sub>「輸入文字」拼塊：照要顯示的樣子輸入，App 自動加單引號（只有單引號本身要寫成 '\''），不需要自己加反斜線</sub> | `echo \"Hello World with strange\' characters \\ \* \[ \} \~ \\\\ \. \"` | `echo '"Hello World with strange'\'' characters \ * [ } ~ \\ ."'` | ✅ |

## 這一章新增的核心功能

1. **一行多個指令，cd 的效果會留下來**：`ShellSession.runLine`。`cd /etc && ls`、`cd etc || cd /etc` 要由 shell 決定走哪邊，不能由 App 拆開執行，所以整行送給 shell，結束時由 shell 回報最後的目錄：
   ```
   cd -- /上一個位置 2>/dev/null       ← 讓 cd - 有效（zsh 不看 OLDPWD 變數，要真的切過去）
   cd -- /home/tester || exit 1
   trap '{ …回報 $PWD 與 $OLDPWD… } 2>/dev/null 3>/dev/null' EXIT
   cd /etc && ls
   ```
   - 回報夾在 stdout 裡（控制字元＋每次不同的代碼），`DirectoryReport` 把它取出來，不會顯示；輸出被切成兩段收到時也能處理。
   - 不影響結束碼；`set -x` 不會顯示這一段；中途停止時目前位置不變。
2. **練習框架**：`.line`（整行）、`.background`（背景執行，這一章結束時停止）、`StepResult.seconds`（花了多少時間）。
3. 單元測試：`ShellLineTests`（5 個，在這台 Mac 的 zsh 與 bash 執行）。

## 和課本不同的地方

| 題 | 課本 | 這裡 | 原因 |
|---|---|---|---|
| 5 | 只有一行 | 先 `cd` 回家目錄 | 上一題已經在 /etc |
| 6、10 | `echo it worked`、用反斜線跳脫 | `echo 'it worked'`、整段加單引號 | 「輸入文字」拼塊一律加單引號，不需要自己跳脫 |
| 7 | 只有說明 | 實際執行，檢查花了 6 秒 | |
| 8 | 回到提示字元，結束時顯示 `[1]+ Done` | 留在紀錄裡「背景執行中」，結束時顯示結束碼，可以單獨停止；中斷連線時一起結束 | 使用者的選擇。SSH 的每個指令有自己的 channel，背景執行的指令不需要真的加 `&`（加了的話 shell 馬上結束，就沒辦法停止它） |
| 9 | 一行 | 先建立 file55，同一行執行兩次 | 看到成功與失敗兩種結果 |

13.7 的 `#` 註解與 13.8.1 的行尾反斜線沒有練習題，沒有做成拼塊。

## 拼塊需求

| 拼塊 | 指令 | 題 | 備註 |
|---|---|---|---|
| 然後（新） | `;` | 3、6 | 連接拼塊：前後各是一條原本的管線，或單獨一塊「切換目錄」 |
| 成功才（新） | `&&` | 4、6、9 | |
| 失敗才（新） | `\|\|` | 5、6、9 | |
| 背景執行（新） | `&` | 8 | 只能在最後；整行有 `;` 時不能用（`&` 只作用在最後一個 `;` 之後） |
| 等待（新） | `sleep 秒數` | 7、8 | |
