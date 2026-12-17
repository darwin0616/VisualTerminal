# 第 19 章 filters（練習 19.13，8 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 19 章，解答見 19.14。
- 執行方式：`.build/debug/vt-exercises 19 --trust`（測試伺服器 127.0.0.1:2222）
- 在家目錄建立 `bashusers.txt`、`onlineusers.txt`、`text`、`text2`、`DICT`，結束時刪除；已經有同名檔案時不會開始。

## 目前狀態：核心 8/8、拼塊 8/8（`vt-filter-blocks`，見 [`evaluation/14-filter-blocks.md`](../evaluation/14-filter-blocks.md)）

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | 把所有使用 bash 的帳號排序後存到 bashusers.txt。<br><sub>新拼塊「取出欄位」（cut）</sub> | `grep bash /etc/passwd \| cut -d: -f1 \| sort > bashusers.txt` | `cat /etc/passwd \| grep -F -- bash \| cut -d: -f1 \| sort > bashusers.txt`<br>`cat bashusers.txt` | ✅ |
| 2 | 把所有登入中的使用者排序後存到 onlineusers.txt。<br><sub>新拼塊「登入的使用者」（who）。只有終端機裝置才算登入，所以先在第二個分頁開「終端機裝置」</sub> | `who \| cut -d' ' -f1 \| sort > onlineusers.txt` | `［第二個終端機］tty; who am i; sleep infinity`<br>`who \| cut -d' ' -f1 \| sort > onlineusers.txt`<br>`cat onlineusers.txt`<br>`［第二個終端機］Ctrl-C` | ✅ |
| 3 | 列出 /etc 裡檔名有 conf 的檔案。 | `ls /etc \| grep conf` | `ls /etc \| grep -F -- conf` | ✅ |
| 4 | 列出 /etc 裡檔名有 conf（不分大小寫）的檔案，並排序。 | `ls /etc \| grep -i conf \| sort` | `ls /etc \| grep -i -F -- conf \| sort` | ✅ |
| 5 | 從 /sbin/ifconfig 的輸出，只顯示 IP 位址與子網路遮罩。<br><sub>新拼塊「網路設定」（ifconfig）、「轉換字元」（tr -s）</sub> | `/sbin/ifconfig \| head -2 \| grep 'inet ' \| tr -s ' ' \| cut -d' ' -f3,5` | `/sbin/ifconfig`<br>`/sbin/ifconfig \| head -n 2 \| grep -F -- 'inet ' \| tr -s ' ' \| cut -d' ' -f3,5` | ✅ |
| 6 | 刪除所有不是英文字母的字元。<br><sub>課本列出要刪除的符號；「轉換字元」也可以反過來，只保留字母、空白與換行（tr -cd）</sub> | `cat text \| tr -d ',!$?.*&^%#@;()-'` | `echo 'This is, yes really! , a text with ?&* too many str$ange# characters ;-)' > text`<br>`cat text \| tr -d ',!$?.*&^%#@;()-'`<br>`cat text \| tr -cd 'a-zA-Z \n'` | ✅ |
| 7 | 讀取文字檔，每個單字顯示一行。 | `cat text2 \| tr ' ' '\n'` | `echo 'it is very cold today without the sun' > text2`<br>`cat text2 \| tr ' ' '\n'` | ✅ |
| 8 | 用指令做拼字檢查。<br><sub>新拼塊「比較清單」（comm）：只列出字典裡沒有的字</sub> | `echo "The zun is shining today" > text`<br>`cat > DICT`<br>`cat text \| tr 'A-Z ' 'a-z\n' \| sort \| uniq \| comm -23 - DICT` | `echo 'The zun is shining today' > text`<br>`cat <<'EOF' > DICT`<br>`is`<br>`shining`<br>`sun`<br>`the`<br>`EOF`<br>`cat text \| tr 'A-Z ' 'a-z\n' \| sort \| uniq \| comm -23 - DICT` | ✅ |

## 這一章新增的功能

| 拼塊 | 指令 | 題 | 備註 |
|---|---|---|---|
| 取出欄位（新） | `cut -d: -f1,3`、`cut -c2-7` | 1、2、5 | 分隔字元只能一個；留空是 Tab |
| 轉換字元（新） | `tr`、`tr -d`、`tr -cd`、`tr -s` | 5～8 | 空白不會被去掉；`\n`、`\t`、`a-z` 由 tr 解讀 |
| 比較清單（新） | `comm -23 - 檔案`、`-12`、`-13` | 8 | 兩邊都要先排序 |
| 同時存檔（新） | `tee`、`tee -a` | — | 會寫入檔案，執行前先確認；`noclobber` 對它沒有作用 |
| 登入的使用者（新） | `who` | 2 | 只列出有終端機裝置的登入 |
| 網路設定（新） | `/sbin/ifconfig`、`ip addr` | 5 | |
| 搜尋 | `grep -A1`、`-B1`、`-C1` | — | 課本 19.3 |
| 取代 | `sed s/a/b/`（不加 g） | — | 課本 19.11 |
| 計算行數 | `wc -w`、`wc -c`、`wc` | — | 課本 19.6 |
| 排序 | `sort -k3` | — | 課本 19.7 |
| 去除重複 | `uniq`、`uniq -c` | 8 | 課本 19.8；預設仍是 `sort -u` |

核心：`ShellQuote.isColumnList` 檢查欄位清單，單元測試 `ColumnListTests`（2 個）。

## 和課本不同的地方

| 題 | 課本 | 這裡 | 原因 |
|---|---|---|---|
| 1 | `grep bash /etc/passwd` | `cat /etc/passwd \| grep -F -- bash` | 搜尋拼塊是過濾，前面要有資料來源 |
| 2 | `who \| …` | 先開「終端機裝置」 | 測試伺服器上沒有其他人登入 |
| 5 | `head -2`、`grep 'inet '` | `head -n 2`、`grep -F -- 'inet '` | 寫法不同，作用相同 |
| 6 | `tr -d` 列出符號 | 另外示範 `tr -cd 'a-zA-Z \n'` | 只保留字母、空白與換行，不用列出全部符號 |

沒有做：`sed '/BE/d'`（用搜尋的「排除含有的行」）、`od -b`（第 11 章的位元組內容已經有八進位）。
