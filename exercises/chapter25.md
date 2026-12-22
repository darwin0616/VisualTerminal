# 第 25 章 scripting parameters（練習 25.7，4 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 25 章，解答見 25.8（第 3、4 題課本沒有解答，script 由 Claude 寫）。
- 執行方式：`.build/debug/vt-exercises 25 --trust`（測試伺服器 127.0.0.1:2222）
- 在家目錄建立 `params/`（script、設定檔、測試檔），第 4 題的記錄檔是 `/tmp/params.log`；結束時刪除，已經有同名檔案時不會開始。
- 「執行 script」拼塊新增參數欄位（`$1`、`$2`…，和檔案拼塊一樣可以用萬用字元、有空白的會加引號），執行時可以在輸出紀錄下方輸入回答（script 裡的 `read`）。
- 和課本不同的地方：
  - 第 1 題多試一個有空白的參數 `'33 42'`。
  - 第 3 題依序試 4 種情況：不能寫入的檔案、已經可以寫入、別人的 `/etc/passwd`、不存在的檔案。
  - 第 4 題關掉記錄開關用第 21 章的「修改檔案內容（sed -i）」，關掉之後再執行，記錄檔沒有增加。

## 目前狀態：核心 4/4、拼塊 4/4（`vt-script-blocks` 第 2c、5c 節，見 [`evaluation/18-script-parameters.md`](../evaluation/18-script-parameters.md)）

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | script 收到四個參數，倒過來輸出。<br><sub>「執行 script」的新欄位：參數（$1、$2…）。多試一個有空白的參數：'33 42' 是同一個參數，但 echo $3 沒加引號，輸出時看不出來</sub> | `echo $4 $3 $2 $1` | `cd params`<br>`cat <<'EOF' > reverse.bash`<br>`#!/bin/bash`<br>`echo $4 $3 $2 $1`<br>`EOF`<br>`bash reverse.bash one two three four`<br>`bash reverse.bash one two '33 42' four` | ✅ |
| 2 | script 收到兩個檔名，輸出它們存不存在。 | `#!/bin/bash`<br>`if [ -f $1 ]`<br>`then echo $1 exists!`<br>`else echo $1 not found!`<br>`fi`<br>`if [ -f $2 ]`<br>`then echo $2 exists!`<br>`else echo $2 not found!`<br>`fi` | `cat <<'EOF' > exists.bash`<br>`#!/bin/bash`<br>`if [ -f $1 ]`<br>`then echo $1 exists!`<br>`else echo $1 not found!`<br>`fi`<br>`if [ -f $2 ]`<br>`then echo $2 exists!`<br>`else echo $2 not found!`<br>`fi`<br>`EOF`<br>`touch a.txt`<br>`bash exists.bash a.txt b.txt` | ✅ |
| 3 | script 詢問檔名，檢查檔案存在、是自己的、可以寫入；不能寫入時改成可以寫入。<br><sub>執行時在輸出紀錄下方輸入檔名（script 裡的 read）。依序試：不能寫入的 a.txt（改成可以寫入）、再一次（已經可以寫入）、別人的 /etc/passwd、不存在的檔案</sub> | `（課本沒有解答）` | `cat <<'EOF' > check.bash`<br>`#!/bin/bash`<br>`echo -n "Enter a filename: "`<br>`read file`<br>`if [ ! -e "$file" ]`<br>`then echo "$file does not exist"; exit 1`<br>`fi`<br>`if [ ! -O "$file" ]`<br>`then echo "you do not own $file"; exit 1`<br>`fi`<br>`if [ -w "$file" ]`<br>`then echo "$file is writable"`<br>`else echo "$file is not writable, making it writable"; chmod u+w "$file"`<br>`fi`<br>`EOF`<br>`chmod a-w a.txt`<br>`bash check.bash［輸入 a.txt⏎］`<br>`bash check.bash［輸入 a.txt⏎］`<br>`bash check.bash［輸入 /etc/passwd⏎］`<br>`bash check.bash［輸入 nothere⏎］` | ✅ |
| 4 | 替上一題的 script 做設定檔，裡面有記錄開關；開啟時把每一步寫到 /tmp 的記錄檔。<br><sub>script 用 . ./check.conf 讀設定檔（25.4）。關掉記錄用第 21 章的「修改檔案內容（sed -i）」；關掉之後再執行，記錄檔沒有增加</sub> | `（課本沒有解答）` | `cat <<'EOF' > check.conf`<br>`# configuration of check.bash`<br>`# logging: yes or no`<br>`logging=yes`<br>`logfile=/tmp/params.log`<br>`EOF`<br>`cat <<'EOF' > check.bash`<br>`#!/bin/bash`<br>`. ./check.conf`<br>`log() { if [ "$logging" = "yes" ]; then echo "$*" >> "$logfile"; fi; }`<br>`echo -n "Enter a filename: "`<br>`read file`<br>`log "asked for a filename, got $file"`<br>`if [ ! -e "$file" ]`<br>`then echo "$file does not exist"; log "$file does not exist"; exit 1`<br>`fi`<br>`if [ ! -O "$file" ]`<br>`then echo "you do not own $file"; log "$file is not owned by $USER"; exit 1`<br>`fi`<br>`if [ -w "$file" ]`<br>`then echo "$file is writable"; log "$file is writable"`<br>`else echo "$file is not writable, making it writable"; chmod u+w "$file"; log "chmod u+w $file"`<br>`fi`<br>`EOF`<br>`chmod a-w a.txt`<br>`bash check.bash［輸入 a.txt⏎］`<br>`cat /tmp/params.log`<br>`sed -i s/logging=yes/logging=no/ check.conf`<br>`bash check.bash［輸入 a.txt⏎］`<br>`cat /tmp/params.log`<br>`cd ..` | ✅ |
