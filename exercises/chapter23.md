# 第 23 章 scripting introduction（練習 23.9，7 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 23 章，解答見 23.10。第 0 題（每個 script 取不同的名字）併入第 1 題；第 7 題多做 23.7 的 `bash -x`。
- 執行方式：`.build/debug/vt-exercises 23 --trust`（測試伺服器 127.0.0.1:2222）
- 在家目錄建立 `first.bash`、`second.bash`，結束時刪除；已經有同名檔案時不會開始。
- 測試伺服器的 Dockerfile 加上 ksh（第 3 題的 `#!/bin/ksh`）。
- 和課本不同的地方：
  - 第 2、3 題的 script 多一行 `ps -p $$ -o args=`，顯示實際執行 script 的 shell（`/bin/bash` 或 `/bin/ksh`）。
  - 多行的 script 用 `cat <<'EOF' > 檔名` 寫入（App 的「輸入文字」拼塊），課本是用 vi 編輯。
  - source 之後的變數由 App 記住：執行前記下所有變數，結束時由 bash 回報新增、改變或移除的變數（只支援 bash）。

## 目前狀態：核心 7/7、拼塊 7/7（`vt-script-blocks`，見 [`evaluation/17-script-blocks.md`](../evaluation/17-script-blocks.md)）

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | 寫一個輸出城市名稱的 script。<br><sub>第 0 題（每個 script 取不同的名字）併在這裡。新拼塊「變更權限（chmod）」與「執行 script」</sub> | `echo 'echo Antwerp' > first.bash`<br>`chmod +x first.bash`<br>`./first.bash → Antwerp` | `echo 'echo Antwerp' > first.bash`<br>`chmod +x first.bash`<br>`./first.bash` | ✅ |
| 2 | 讓 script 一定用 bash 執行。<br><sub>多加一行 ps -p $$ -o args=，顯示實際執行 script 的 shell</sub> | `#!/bin/bash`<br>`echo Antwerp` | `cat <<'EOF' > first.bash`<br>`#!/bin/bash`<br>`ps -p $$ -o args=`<br>`echo Antwerp`<br>`EOF`<br>`./first.bash` | ✅ |
| 3 | 讓 script 一定用 Korn shell 執行。<br><sub>測試伺服器加裝 ksh。檔名是 .bash 但用 ksh 執行，課本也說這樣容易誤會</sub> | `#!/bin/ksh`<br>`echo Antwerp` | `cat <<'EOF' > first.bash`<br>`#!/bin/ksh`<br>`ps -p $$ -o args=`<br>`echo Antwerp`<br>`EOF`<br>`./first.bash` | ✅ |
| 4 | 寫一個 script，設定兩個變數並輸出它們的值；script 結束後變數就不見了。 | `#!/bin/bash`<br>`var33=300`<br>`var42=400`<br>`echo $var33 $var42` | `cat <<'EOF' > second.bash`<br>`#!/bin/bash`<br>`var33=300`<br>`var42=400`<br>`echo $var33 $var42`<br>`EOF`<br>`chmod +x second.bash`<br>`./second.bash`<br>`echo "[$var33 $var42]"` | ✅ |
| 5 | 用 source 執行，讓變數留在目前的 shell。<br><sub>App 在 source 之前記下所有變數，結束時記住 script 新增、改變或移除的變數</sub> | `source second.bash` | `source second.bash`<br>`echo "[$var33 $var42]"` | ✅ |
| 6 | source 有更短的寫法：一個點。<br><sub>先移除 var33，確認是點重新設定的</sub> | `. ./second.bash` | `unset var33`<br>`echo "[$var33 $var42]"`<br>`. ./second.bash`<br>`echo "[$var33 $var42]"` | ✅ |
| 7 | 在 script 裡加上註解；用 bash -x 追蹤時看不到註解（23.7）。<br><sub>加上課本 23.7 的 bash -x：追蹤的是展開後的指令，沒有註解</sub> | `#!/bin/bash`<br>`# script to test variables and sourcing`<br>`# define two variables`<br>`var33=300`<br>`var42=400`<br>`# output the value of these variables`<br>`echo $var33 $var42` | `cat <<'EOF' > second.bash`<br>`#!/bin/bash`<br>`# script to test variables and sourcing`<br>`# define two variables`<br>`var33=300`<br>`var42=400`<br>`# output the value of these variables`<br>`echo $var33 $var42`<br>`EOF`<br>`./second.bash`<br>`bash -x second.bash` | ✅ |
