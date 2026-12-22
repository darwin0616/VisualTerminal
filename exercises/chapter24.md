# 第 24 章 scripting tests and loops（練習 24.7，6 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 24 章，解答見 24.8。
- 執行方式：`.build/debug/vt-exercises 24 --trust`（測試伺服器 127.0.0.1:2222）
- 在家目錄建立 `loops/`，script 與 .txt 檔都放在裡面，結束時刪除；已經有 `loops` 時不會開始。
- **沒有新拼塊**（使用者決定）：每一題都用「輸入文字」寫 script、「存到檔案」存檔、「執行 script」的「用 bash 執行」執行。
- 和課本不同的地方：
  - 課本 PDF 的解答排版錯亂（echo 跑到 done 後面），這裡照題意把 echo 放回迴圈裡。
  - 第 5 題多做一次沒有 .txt 檔的情況：`*.txt` 沒有符合時保留原樣，會數成 1，說明第 6 題為什麼要加 if。
  - 第 6 題課本把最後的 echo 放在 fi 後面，沒有檔案時會多印一行「There are  files」；這裡放進 else。
  - 第 2 題輸出 17000 行（約 65 萬字），App 的輸出紀錄每一筆最多保留 20 萬字，超過的部分會截斷並註明；完整結果由核心在伺服器上檢查。

## 目前狀態：核心 6/6、拼塊 6/6（`vt-script-blocks` 第 2b、5b 節，見 [`evaluation/17-script-blocks.md`](../evaluation/17-script-blocks.md)）

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | 用 for 迴圈從 3 數到 7。<br><sub>script 用「輸入文字」＋「存到檔案」寫入，用「執行 script」的「用 bash 執行」執行（不需要 chmod）</sub> | `#!/bin/bash`<br>`for i in 3 4 5 6 7`<br>`do`<br>`echo Counting from 3 to 7, now at $i`<br>`done` | `cd loops`<br>`cat <<'EOF' > for.bash`<br>`#!/bin/bash`<br>`for i in 3 4 5 6 7`<br>`do`<br>`echo Counting from 3 to 7, now at $i`<br>`done`<br>`EOF`<br>`bash for.bash` | ✅ |
| 2 | 用 for 迴圈從 1 數到 17000。<br><sub>`seq 1 17000` 是內嵌的指令（第 15 章），產生 1 到 17000</sub> | `#!/bin/bash`<br>`for i in `seq 1 17000``<br>`do`<br>`echo Counting from 1 to 17000, now at $i`<br>`done` | `cat <<'EOF' > seq.bash`<br>`#!/bin/bash`<br>`for i in `seq 1 17000``<br>`do`<br>`echo Counting from 1 to 17000, now at $i`<br>`done`<br>`EOF`<br>`bash seq.bash` | ✅ |
| 3 | 用 while 迴圈從 3 數到 7。 | `#!/bin/bash`<br>`i=3`<br>`while [ $i -le 7 ]`<br>`do`<br>`echo Counting from 3 to 7, now at $i`<br>`let i=i+1`<br>`done` | `cat <<'EOF' > while.bash`<br>`#!/bin/bash`<br>`i=3`<br>`while [ $i -le 7 ]`<br>`do`<br>`echo Counting from 3 to 7, now at $i`<br>`let i=i+1`<br>`done`<br>`EOF`<br>`bash while.bash` | ✅ |
| 4 | 用 until 迴圈從 8 倒數到 4。 | `#!/bin/bash`<br>`i=8`<br>`until [ $i -lt 4 ]`<br>`do`<br>`echo Counting down from 8 to 4, now at $i`<br>`let i=i-1`<br>`done` | `cat <<'EOF' > until.bash`<br>`#!/bin/bash`<br>`i=8`<br>`until [ $i -lt 4 ]`<br>`do`<br>`echo Counting down from 8 to 4, now at $i`<br>`let i=i-1`<br>`done`<br>`EOF`<br>`bash until.bash` | ✅ |
| 5 | 數出目前目錄有幾個 .txt 結尾的檔案；沒有 .txt 檔時結果是錯的。<br><sub>多做一次沒有 .txt 檔的情況：*.txt 沒有符合時保留原樣，所以會數成 1，第 6 題修正</sub> | `#!/bin/bash`<br>`let i=0`<br>`for file in *.txt`<br>`do`<br>`let i++`<br>`done`<br>`echo "There are $i files ending in .txt"` | `cat <<'EOF' > count.bash`<br>`#!/bin/bash`<br>`let i=0`<br>`for file in *.txt`<br>`do`<br>`let i++`<br>`done`<br>`echo "There are $i files ending in .txt"`<br>`EOF`<br>`touch a.txt b.txt c.txt`<br>`bash count.bash`<br>`rm a.txt b.txt c.txt`<br>`bash count.bash` | ✅ |
| 6 | 加上 if，沒有 .txt 檔時也正確。<br><sub>課本解答最後的 echo 放在 fi 後面，沒有檔案時會多印一行「There are  files」；這裡把它放進 else</sub> | `#!/bin/bash`<br>`ls *.txt > /dev/null 2>&1`<br>`if [ $? -ne 0 ]`<br>`then echo "There are 0 files ending in .txt"`<br>`else`<br>`let i=0`<br>`for file in *.txt`<br>`do`<br>`let i++`<br>`done`<br>`echo "There are $i files ending in .txt"`<br>`fi` | `cat <<'EOF' > count.bash`<br>`#!/bin/bash`<br>`ls *.txt > /dev/null 2>&1`<br>`if [ $? -ne 0 ]`<br>`then echo "There are 0 files ending in .txt"`<br>`else`<br>`let i=0`<br>`for file in *.txt`<br>`do`<br>`let i++`<br>`done`<br>`echo "There are $i files ending in .txt"`<br>`fi`<br>`EOF`<br>`bash count.bash`<br>`touch a.txt b.txt`<br>`bash count.bash`<br>`cd ..` | ✅ |
