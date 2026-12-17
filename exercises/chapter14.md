# 第 14 章 shell variables（練習 14.13，11 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 14 章，解答見 14.14。
- 執行方式：`.build/debug/vt-exercises 14 --trust`（測試伺服器 127.0.0.1:2222）
- 課本有兩個第 6 題，這裡標成 6a、6b。
- 只在工作階段裡設定變數，不改動伺服器上的檔案。

## 目前狀態：核心 11/11、拼塊 11/11（`vt-variable-blocks`，見 [`evaluation/09-variable-blocks.md`](../evaluation/09-variable-blocks.md)）

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | 用 echo 顯示 Hello 加上你的使用者名稱（要用 bash 變數）。<br><sub>「輸入文字」拼塊開啟「代入變數」：改用雙引號，$USER 會換成值；沒開啟時是單引號，照原樣顯示 $USER</sub> | `echo Hello $USER` | `echo "Hello $USER"` | ✅ |
| 2 | 建立變數 answer，值是 42。<br><sub>新拼塊「變數」：設定。App 會記住，之後的指令都看得到（這裡用 echo 確認）</sub> | `answer=42` | `answer=42`<br>`echo "$answer"` | ✅ |
| 3 | 把 $LANG 的值複製到 $MyLANG。<br><sub>測試伺服器沒有設定 LANG，所以先設定。值開啟「代入變數」，由 shell 代入</sub> | `MyLANG=$LANG` | `export LANG=C.UTF-8`<br>`MyLANG="$LANG"`<br>`echo "$MyLANG"` | ✅ |
| 4 | 列出目前所有的 shell 變數。<br><sub>新拼塊「變數清單」：全部（set）。輸出紀錄可以捲動，不需要 \| more</sub> | `set`<br>`set\|more on Ubuntu/Debian` | `set` | ✅ |
| 5 | 列出所有已匯出的變數。<br><sub>「變數清單」：已匯出（env）</sub> | `env`<br>`export`<br>`declare -x` | `env` | ✅ |
| 6a | env 和 set 會顯示你的變數嗎？<br><sub>「變數清單」後面接「搜尋」。env 沒有（0 行，因為 answer 沒有匯出），set 有</sub> | `env \| more`<br>`set \| more` | `env \| grep -F -- answer \| wc -l`<br>`set \| grep -F -- answer=` | ✅ |
| 6b | 移除變數 answer。<br><sub>「變數」拼塊：移除。不存在的變數會代入空白</sub> | `unset answer` | `unset answer`<br>`echo "[$answer]"` | ✅ |
| 7 | 建立兩個變數，匯出其中一個。<br><sub>兩個「變數」拼塊用「然後（;）」連接，第二個勾選匯出</sub> | `var1=1; export var2=2` | `var1=1 ; export var2=2` | ✅ |
| 8 | 在互動的子 shell 裡顯示匯出的變數。<br><sub>新拼塊「子 shell（bash）」：執行後在輸入欄打指令，「結束輸入」離開。沒有匯出的 var1 是空的</sub> | `bash`<br>`echo $var2` | `bash［輸入 echo "var1=$var1 var2=$var2"⏎］` | ✅ |
| 9 | 建立值為 Dumb 和 do 的兩個變數，用它們顯示 Dumbledore。<br><sub>變數後面直接接文字時要用 ${ }，否則會變成找 $varxle</sub> | `varx=Dumb; vary=do`<br>`echo ${varx}le${vary}re` | `varx=Dumb ; vary=do`<br>`echo "${varx}le${vary}re"` | ✅ |
| 10 | 在 bash 的說明文件中找出反斜線跳脫字元的清單，並在 PS1 提示字元加上時間。<br><sub>設定 PS1 之後，輸出紀錄的提示字元會跟著改（由 bash 自己展開）。\t 是時間、\u 使用者、\h 主機、\W 目前目錄</sub> | `PS1='\t \u@\h \W$ '` | `MANPAGER=cat MANWIDTH=80 man bash \| col -bx \| grep -F -- 'the current time in 24-hour HH:MM:SS format'`<br>`PS1='\t \u@\h \W$ '` | ✅ |

## 這一章新增的核心功能

1. **變數的效果留到下一個指令**：SSH 的每個指令都是新的 shell，變數會消失，所以由 App 記住、每次補在指令前面（和別名相同）。值由 shell 決定，不是 App 猜的：執行時告訴 `ShellSession.runLine` 這一行會改變哪些變數，結束時由 shell 回報它們的狀態與值（和目前位置用同一個回報）。
   - `MyLANG="$LANG"`、`false && x=1` 都照實際結果；中途停止時不變。
   - 唯讀的變數（`UID=5`）顯示 shell 的錯誤，不記住。
   - `unset` 登入時就有的變數（例如 `HOME`）也有效。
   - 執行 `set` 時，看不到 App 補在前面的指令（先移除 `BASH_EXECUTION_STRING`）。
2. **`ShellQuote.expanding`**：雙引號，只讓 `$NAME`、`${NAME}` 代入；`$(…)`、反引號等都加反斜線，不會執行。
3. **提示字元 `ShellSession.promptRequest`**：設定過 PS1 時，由 shell 自己展開（bash 是 `${PS1@P}`，zsh 是 `${(%)PS1}`），App 不解讀 `\t`、`\u`。顏色控制碼會去掉。
4. 單元測試：`ShellVariableTests`（6 個，在這台 Mac 的 zsh 與 bash 執行）。

## 和課本不同的地方

| 題 | 課本 | 這裡 | 原因 |
|---|---|---|---|
| 1、9 | `echo Hello $USER` | `echo "Hello $USER"` | 「輸入文字」一律加引號；開啟「代入變數」時改用雙引號 |
| 3 | 一行 | 先設定 `LANG` | 測試伺服器沒有設定 LANG |
| 4、6a | `set \| more` | `set`、後面接「搜尋」 | 輸出紀錄可以捲動 |
| 8 | `bash` 之後打 `echo $var2` | 「子 shell」拼塊，在輸入欄打指令 | 真的啟動另一個 bash；沒有提示字元（輸入不是終端機） |
| 10 | 提示字元立刻改變 | 下一個指令起，紀錄的提示字元跟著改 | 時間是伺服器的時間（測試伺服器是 UTC） |

在「這台 Mac」（zsh）設定 PS1 要用 zsh 的寫法（例如 `%T %n %~ `），課本的 `\t \u` 是 bash 專用。

## 拼塊需求

| 拼塊 | 指令 | 題 | 備註 |
|---|---|---|---|
| 變數（新） | `x=值`、`export x=值`、`export x`、`unset x` | 2、3、6b、7、9、10 | 可以放在一行多個指令裡，不能在背景執行 |
| 變數清單（新） | `set`、`env` | 4、5、6a | 後面可以接過濾 |
| 子 shell（新） | `bash` | 8 | 執行中可以輸入指令 |
| 輸入文字（加「代入變數」） | `echo "…$USER…"` | 1、2、3、6b、9 | |
