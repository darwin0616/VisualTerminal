# 第 15 章 shell embedding and options（練習 15.3，8 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 15 章，解答見 15.4。
- 執行方式：`.build/debug/vt-exercises 15 --trust`（測試伺服器 127.0.0.1:2222）
- 只讀取資料、在工作階段裡改設定，不改動伺服器上的檔案。

## 目前狀態：核心 8/8、拼塊 8/8（`vt-embed-blocks`，見 [`evaluation/10-embed-blocks.md`](../evaluation/10-embed-blocks.md)）

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | 在 bash 的說明文件中找出 shell 選項的清單。set -u 和 set -o nounset 有什麼不同？<br><sub>「說明文件」接「搜尋」。說明寫著 nounset：Same as -u，兩個完全相同</sub> | `（說明：man bash 搜尋 nounset，兩個意思相同）` | `MANPAGER=cat MANWIDTH=80 man bash \| col -bx \| grep -F -- nounset` | ✅ |
| 2 | 開啟 nounset，確認使用不存在的變數時會顯示錯誤。<br><sub>新拼塊「檢查變數（set -u）」。之後代入不存在的變數會顯示 unbound variable</sub> | `set -u`<br>`OR`<br>`set -o nounset` | `set -u`<br>`echo "$nosuchvar"` | ✅ |
| 3 | 關閉 nounset。<br><sub>關閉後，不存在的變數又會代入空白</sub> | `set +u`<br>`OR`<br>`set +o nounset` | `set +u`<br>`echo "$nosuchvar"` | ✅ |
| 4 | 在內嵌的 shell 裡執行 cd /var 和 ls。<br><sub>新的連接拼塊「內嵌 $( )」：左邊整段在子 shell 執行，輸出當成右邊指令的參數。換行會變成空白，而且目前位置不會改變</sub> | `echo $(cd /var ; ls)` | `echo $(cd /var ; ls)` | ✅ |
| 5 | 在內嵌的 shell 裡建立變數 embvar 並顯示。目前的 shell 裡有這個變數嗎？<br><sub>第一行顯示 emb，第二行是空的：子 shell 裡的變數不會影響外面</sub> | `echo $(embvar=emb;echo $embvar) ; echo $embvar` | `echo $(embvar=emb ; echo "$embvar") ; echo "$embvar"` | ✅ |
| 6 | 說明 set -x 的作用，有用嗎？<br><sub>「顯示展開」拼塊（第 12 章）。內嵌的指令也會顯示：子 shell 執行的是 ++ 開頭，外面是 + 開頭</sub> | `（說明：執行前顯示 shell 展開後的指令，方便找問題）` | `set -x`<br>`echo $(which passwd)`<br>`set +x` | ✅ |
| 7 | （選做）在 echo First; echo Middle; echo Last 加上剛好四個字元，讓輸出變成 FirstMiddleLast。<br><sub>「輸入文字」勾選「不換行（-n）」，用「然後（;）」連接</sub> | `echo -n First; echo -n Middle; echo Last` | `echo -n First ; echo -n Middle ; echo Last` | ✅ |
| 8 | 用內嵌的 which 指令，顯示 passwd 指令的詳細資料（ls -l）。<br><sub>「指令類型」which →「內嵌 $( )」→「列出目錄」-l</sub> | `ls -l $(which passwd)` | `ls -l $(which passwd)` | ✅ |

## 這一章新增的功能

1. **內嵌 `$( )` 是連接拼塊**：左邊整段先在子 shell 執行，輸出當成右邊指令的參數。拼塊的順序就是執行的順序：
   - 〔指令類型 which passwd〕〔內嵌〕〔列出目錄 -l〕→ `ls -l $(which passwd)`
   - 〔切換目錄 /var〕〔然後〕〔列出目錄〕〔內嵌〕〔輸入文字，不用填〕→ `echo $(cd /var ; ls)`
   - 可以多層：〔目前位置〕〔內嵌〕〔列出目錄〕〔內嵌〕〔輸入文字〕→ `echo $(ls $(pwd))`
   - 內嵌包住它左邊的**全部**，不只前一段。
   - 內嵌裡有寫入或刪除時，整行執行前一樣會先確認；內嵌裡的切換目錄與變數不影響外面。
2. **`set -u`**：和 `set -x` 一樣由工作階段記住（`ShellSession.setNounset`）。App 自己的回報與提示字元不受影響。
3. 單元測試：`ShellVariableTests.nounset`（zsh 與 bash）。

## 和課本不同的地方

| 題 | 課本 | 這裡 | 原因 |
|---|---|---|---|
| 1、6 | 只有說明 | 實際搜尋說明文件、實際開啟 `set -x` 看內嵌 | |
| 5 | `echo $embvar` | `echo "$embvar"` | 「代入變數」一律用雙引號 |

課本 15.1 的反引號（`` `…` ``）和 `$( )` 作用相同但不能多層，沒有做成拼塊。15.2 的 `echo $-`、`set -C` 沒有練習題，也沒有做。

## 拼塊需求

| 拼塊 | 指令 | 題 | 備註 |
|---|---|---|---|
| 內嵌 $( )（新） | `$( )` | 4、5、6、8 | 右邊可以接：輸入文字、列出目錄、讀取檔案、檔案類型 |
| 檢查變數（新） | `set -u`、`set +u` | 2、3 | 只能單獨使用 |
