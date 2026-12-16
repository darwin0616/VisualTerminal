# 第 8 章 working with directories（練習 8.8，18 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 8 章，解答見 8.9。
- 第 7 章 man pages 沒有練習題；man、whatis、man -k、whereis 已經在測試伺服器上確認可以使用，之後做「說明文件」拼塊時一起驗證。
- 執行方式：`.build/debug/vt-exercises 8 --trust`（第 9～13 章見 [chapter09](chapter09.md)、[chapter10](chapter10.md)、[chapter11](chapter11.md)、[chapter12](chapter12.md)、[chapter13](chapter13.md)）（測試伺服器 127.0.0.1:2222，Debian bookworm）
- 和課本一樣**接續操作**：上一題的目前位置會延續到下一題（例如第 9～13 題都留在第 6 題切換到的 `/`）。

## 目前狀態：核心 18/18、拼塊 18/18

這一輪驗證的是 Claude 寫的核心：`ShellSession` 記住目前位置、`cd -`、pushd/popd 目錄堆疊，以及 `ShellQuote.path` 的 `~` 處理。「實際執行的操作」就是之後拼塊必須產生的指令。inkling 做的拼塊已用同一份題目驗收：拼塊組出的操作和下表**逐字相同**，用 App 的 WorkspaceModel 實際做完 18 題也全部通過（`.build/debug/vt-exercise-blocks`，見 [evaluation/04](../evaluation/04-directory-blocks.md)）。

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | 顯示目前所在的目錄 | `pwd` | `pwd` | ✅ |
| 2 | 切換到 /etc | `cd /etc` | `cd /etc` | ✅ |
| 3 | 只按三個鍵回到家目錄<br><sub>拼塊版：「切換目錄」的「家目錄」快捷，一次點擊</sub> | `cd (and the enter key)` | `cd` | ✅ |
| 4 | 只按 11 個鍵切換到 /boot/grub<br><sub>課本考的是 Tab 自動完成；拼塊版之後用「路徑瀏覽／自動完成」取代，這裡只驗證切換結果</sub> | `cd /boot/grub (use the tab key)` | `cd /boot/grub` | ✅ |
| 5 | 回到上一層目錄 | `cd ..` | `cd ..` | ✅ |
| 6 | 切換到根目錄 | `cd /` | `cd /` | ✅ |
| 7 | 列出根目錄的內容 | `ls` | `ls` | ✅ |
| 8 | 用詳細格式列出根目錄 | `ls -l` | `ls -l` | ✅ |
| 9 | 留在原地，列出 /etc 的內容 | `ls /etc` | `ls /etc` | ✅ |
| 10 | 留在原地，列出 /bin 和 /sbin<br><sub>拼塊要能放多個路徑</sub> | `ls /bin /sbin` | `ls /bin /sbin` | ✅ |
| 11 | 留在原地，列出 ~ 的內容<br><sub>~ 不能加引號，否則不會展開成家目錄（ShellQuote.path）</sub> | `ls ~` | `ls ~` | ✅ |
| 12 | 列出家目錄的所有檔案（含隱藏檔） | `ls -al ~` | `ls -al ~` | ✅ |
| 13 | 用易讀的大小列出 /boot | `ls -lh /boot` | `ls -lh /boot` | ✅ |
| 14 | 在家目錄建立 testdir | `mkdir ~/testdir` | `mkdir ~/testdir` | ✅ |
| 15 | 切換到 /etc，留在這裡，在家目錄建立 newdir<br><sub>兩個拼塊依序執行：切換目錄 → 建立目錄</sub> | `cd /etc ; mkdir ~/newdir` | `cd /etc`<br>`mkdir ~/newdir` | ✅ |
| 16 | 一個指令建立 ~/dir1/dir2/dir3 | `mkdir -p ~/dir1/dir2/dir3` | `mkdir -p ~/dir1/dir2/dir3` | ✅ |
| 17 | 刪除 testdir<br><sub>課本解答 rmdir testdir 假設人在家目錄，但照順序做完第 15 題後人在 /etc，會出現 No such file or directory；這裡用 ~/testdir</sub> | `rmdir testdir` | `rmdir ~/testdir` | ✅ |
| 18 | 使用並理解 pushd 和 popd；在 bash 的 man page 裡找到它們的說明<br><sub>目錄堆疊由 app 維護；man 用 MANPAGER=cat 一次輸出全文，再接「搜尋」拼塊（取代 man 裡的 /pushd）</sub> | `cd /bin ; pushd /lib ; pushd /proc ; popd ; popd ; man bash → /pushd` | `cd /bin`<br>`pushd /lib`<br>`pushd /proc`<br>`popd`<br>`popd`<br>`MANPAGER=cat MANWIDTH=80 man bash \| col -bx \| grep -F -- pushd` | ✅ |

## 練習題看出的設計重點

| 發現 | 處理方式 |
|---|---|
| SSH 的每個指令、本機的每次 `zsh -c` 都是新的 shell，`cd` 執行完就失效（第 2～6、15、18 題） | `ShellSession` 記住目前位置，每次執行時在前面加上 `cd -- '目前位置' \|\| exit 1;`；目前位置被刪除時指令會停止，不會跑到其他目錄執行 |
| `~` 加了引號就不會展開（第 11、12、14～17 題） | `ShellQuote.path`：`~` 留在引號外，其餘部分加引號（`~/'a b'`） |
| 課本第 17 題的解答 `rmdir testdir` 假設人在家目錄，但照順序做完第 15 題後人在 /etc，會失敗 | 改用 `~/testdir`；拼塊版要清楚顯示目前位置，並讓路徑欄位可以選「家目錄底下」 |
| 第 4 題考的是 Tab 自動完成 | 拼塊版用「路徑瀏覽／自動完成」取代（之後的階段） |
| 第 18 題要在 man 裡搜尋 `/pushd` | man 用 `MANPAGER=cat` 一次輸出全文，再接「搜尋」拼塊 |
| pushd/popd 是 bash 內建指令，狀態存在 shell 裡 | 目錄堆疊由 `ShellSession` 維護，輸出格式和 bash 相同（`/proc /lib /bin`） |

## 拼塊需求（交給 inkling 的下一階段）

| 拼塊 | 參數 | 分類 | 對應題號 |
|---|---|---|---|
| 目前位置 | 無 | 查詢 | 1 |
| 切換目錄 | 路徑；快捷：家目錄、上一層、根目錄、上一個位置 | 改變狀態 | 2～6、15、18 |
| 列出目錄 | 一或多個路徑；詳細、隱藏檔、易讀大小 | 資料來源 | 7～13 |
| 建立目錄 | 路徑；連同上層一起建立（-p） | 寫入（要確認） | 14～16 |
| 刪除空目錄 | 路徑；-p | 寫入（要確認） | 17 |
| 說明文件 | 指令名稱；完整說明、一行簡介、關鍵字搜尋、檔案位置；章節 | 資料來源 | 18、第 7 章 |
| 目錄堆疊 | pushd 路徑／popd | 改變狀態 | 18 |
