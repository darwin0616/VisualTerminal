# 第 27 章 introduction to users（練習 27.15，8 題中做 5 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 27 章，解答見 27.16。
- 執行方式：`.build/debug/vt-exercises 27 --trust`（測試伺服器 127.0.0.1:2222）
- 不在伺服器上留下任何檔案或帳號。
- **跳過的題目**（2026-12-28 使用者決定）：第 5、6 題（`su`、`su -`）與第 8 題（`sudo`）都要輸入密碼，而且 App 每個拼塊是新的 shell，`su` 之後的拼塊不會用新的身分執行；先不做，第 28 章需要 root 權限時再一起決定。
- 新拼塊：「我的帳號」（whoami、id）、「新增帳號」（useradd）；「登入的使用者」加上 w。
- 和課本不同的地方：
  - 第 2、3 題只有用終端機登入的才算登入，所以先在第二個分頁開「終端機裝置」（和第 19 章第 2 題相同）。
  - 第 7 題一般帳號的 PATH 沒有 `/usr/sbin`，直接打 `useradd` 會像課本一樣 command not found；拼塊用完整路徑 `/usr/sbin/useradd`，結果是課本的第二種情況（Permission denied）。最後用 `id valentina` 確認帳號沒有被建立。

## 目前狀態：核心 5/5、拼塊 5/5（`vt-user-blocks`，見 [`evaluation/19-users.md`](../evaluation/19-users.md)）

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | 只顯示目前登入的帳號名稱。<br><sub>新拼塊「我的帳號」（whoami）；echo $USER 用「輸入文字」並展開變數</sub> | `whoami`<br>`echo $USER` | `whoami`<br>`echo "$USER"` | ✅ |
| 2 | 列出所有登入中的使用者。<br><sub>「登入的使用者」選 who（第 19 章已有）。只有終端機裝置才算登入，所以先在第二個分頁開「終端機裝置」</sub> | `who` | `［第二個終端機］tty; who am i; sleep infinity`<br>`who`<br>`［第二個終端機］Ctrl-C` | ✅ |
| 3 | 列出所有登入中的使用者，以及他們正在執行的指令。<br><sub>「登入的使用者」新增 w 選項：多了閒置時間、CPU 時間與正在執行的指令（WHAT）</sub> | `w` | `［第二個終端機］tty; who am i; sleep infinity`<br>`w`<br>`［第二個終端機］Ctrl-C` | ✅ |
| 4 | 顯示帳號名稱和使用者編號（uid）。<br><sub>「我的帳號」選 id</sub> | `id` | `id` | ✅ |
| 7 | 用一般帳號新增帳號，應該會失敗。<br><sub>新拼塊「新增帳號」（useradd，第 28 章會加選項）。一般帳號的 PATH 沒有 /usr/sbin（和課本一樣，直接打 useradd 會 command not found），所以拼塊用完整路徑 /usr/sbin/useradd；最後用「我的帳號」的 id 加上帳號名稱，確認 valentina 沒有被建立</sub> | `useradd valentina`<br>`/usr/sbin/useradd valentina` | `/usr/sbin/useradd valentina`<br>`id valentina` | ✅ |
