# 第 17 章 file globbing（練習 17.7，17 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 17 章，解答見 17.8。
- 執行方式：`.build/debug/vt-exercises 17 --trust`（測試伺服器 127.0.0.1:2222）
- 在家目錄的 `testdir` 裡練習，結束時刪除；已經有 `testdir` 時不會開始。

## 目前狀態：核心 17/17、拼塊 17/17（`vt-wildcard-blocks`，見 [`evaluation/12-wildcard-blocks.md`](../evaluation/12-wildcard-blocks.md)）

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | 建立測試目錄並進入。 | `mkdir testdir; cd testdir` | `mkdir testdir ; cd testdir` | ✅ |
| 2 | 建立 13 個檔案（最後一個 file 2 的檔名有空白）。<br><sub>檔名有特殊字元時，App 會自動加引號</sub> | `touch file1 file10 file11 file2 File2 File3`<br>`touch file33 fileAB filea fileA fileAAA`<br>`touch "file("`<br>`touch "file 2"` | `touch file1 file10 file11 file2 File2 File3`<br>`touch file33 fileAB filea fileA fileAAA`<br>`touch 'file('`<br>`touch 'file 2'` | ✅ |
| 3 | 列出 file 開頭的檔案。 | `ls file*` | `ls file*` | ✅ |
| 4 | 列出 File 開頭的檔案。 | `ls File*` | `ls File*` | ✅ |
| 5 | 列出 file 開頭、數字結尾的檔案。<br><sub>新功能：[ ] 萬用字元</sub> | `ls file*[0-9]` | `ls file*[0-9]` | ✅ |
| 6 | 列出 file 開頭、英文字母結尾的檔案。<br><sub>課本的 [a-z] 在現在的 bash 只包含小寫，只會列出 filea</sub> | `ls file*[a-z]` | `ls file*[a-zA-Z]` | ✅ |
| 7 | 列出 File 開頭、第五個字元是數字的檔案。 | `ls File[0-9]*` | `ls File[0-9]*` | ✅ |
| 8 | 列出 File 開頭、第五個字元是數字、後面沒有其他字元的檔案。 | `ls File[0-9]` | `ls File[0-9]` | ✅ |
| 9 | 列出英文字母開頭、數字結尾的檔案。<br><sub>和第 6 題相同，課本的 [a-z] 會漏掉 File2、File3</sub> | `ls [a-z]*[0-9]` | `ls [a-zA-Z]*[0-9]` | ✅ |
| 10 | 列出檔名剛好五個字元的檔案。 | `ls ?????` | `ls ?????` | ✅ |
| 11 | 列出 f 或 F 開頭、3 或 A 結尾的檔案。 | `ls [fF]*[3A]` | `ls [fF]*[3A]` | ✅ |
| 12 | 列出 f 開頭、第二個字元是 i 或 R、數字結尾的檔案。 | `ls f[iR]*[0-9]` | `ls f[iR]*[0-9]` | ✅ |
| 13 | 列出不是 F 開頭的檔案。 | `ls [!F]*` | `ls [!F]*` | ✅ |
| 14 | 把 $LANG 的值複製到 $MyLANG。<br><sub>測試伺服器沒有設定 LANG，所以先設定一個值</sub> | `MyLANG=$LANG` | `LANG=C.UTF-8`<br>`MyLANG="$LANG"`<br>`echo "$MyLANG"` | ✅ |
| 15 | 看看 $LANG 對 A-Z、a-z 範圍的影響。<br><sub>課本的年代 [A-Z] 可能包含小寫；現在的 bash（5.0 起預設 globasciiranges）不受 LANG 影響，前後結果相同。測試伺服器也只有 C 系列的語系</sub> | `see example in book` | `ls [A-Z]*`<br>`ls [a-z]*`<br>`LANG=C`<br>`ls [A-Z]*`<br>`ls [a-z]*` | ✅ |
| 16 | ls 可能被駭客換掉了，怎麼用 echo 列出目前目錄的檔案？<br><sub>「輸入文字」的新選項：展開檔名</sub> | `echo *` | `echo *` | ✅ |
| 17 | 除了 cd，還有其他切換目錄的指令嗎？ | `pushd popd` | `pushd /etc`<br>`popd` | ✅ |

## 這一章新增的功能

1. **`[ ]` 萬用字元**（`ShellQuote.glob`）：`*`、`?` 從第 9 章起就會展開，這次加上 `[0-9]`、`[!F]`、`[^F]`、`[[:upper:]]`。
   - 括號裡只接受英文字母、數字、`_ . , -` 和 `[:分類:]`；其他寫法（`[`、`[]`、`[a b]`）當成一般字元。
   - **行為改變**：檔名真的是 `a[1].txt` 時，以前會自動加引號，現在會展開；要關掉「展開萬用字元」。
2. **展開萬用字元的開關**：路徑裡有萬用字元時才出現，預設開啟（對應課本 17.6 用引號避免展開）。
3. **展開檔名**（`echo *`）：「輸入文字」的選項，每個字各自展開；不能和「代入變數」同時開啟。
4. **確認之前列出符合的檔案**（`ShellSession.matches`）：刪除、搬移、複製、批次改名有萬用字元時，先在伺服器上展開（只讀取）。
   - 最多列出 10 個，並顯示總數；目錄的最後有 `/`；有檔名以 `-` 開頭時會提醒。
   - 一行有多個指令時不列出：前面的指令可能會切換目錄或改動檔案。
   - 列出之後到確認之間，如果檔案有變動，實際刪除的會和列出的不同。
5. 單元測試：`WildcardTests`（3 個，bash 與 zsh）。

## 和課本不同的地方

| 題 | 課本 | 這裡 | 原因 |
|---|---|---|---|
| 1 | `mkdir testdir; cd testdir` | `mkdir testdir ; cd testdir` | 只有空白不同 |
| 2 | `touch "file("` | `touch 'file('` | App 自動加單引號 |
| 6、9 | `[a-z]` | `[a-zA-Z]` | 現在的 bash 裡 `[a-z]` 只有小寫，會漏掉 fileA、File2 等 |
| 14 | `MyLANG=$LANG` | 先設定 `LANG=C.UTF-8`，再 `MyLANG="$LANG"` | 測試伺服器沒有設定 LANG |
| 15 | 看課本的例子 | 改變 LANG 前後各列一次，**結果相同** | bash 5.0 起預設 `globasciiranges`；測試伺服器也只有 C 系列語系，看不到課本的現象 |

## 拼塊需求

沒有新的拼塊種類（仍是 45 種），都是現有拼塊的選項。
