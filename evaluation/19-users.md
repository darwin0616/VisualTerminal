# 階段 19：帳號資訊（以 linuxfun 第 27 章練習為驗收標準）

- 日期：2026-12-28
- 模型：inkling-2-mini（Ollama，think=minimal，seed 42，num_ctx 32768）
- 需求原文：[`19a`](../steps/19a-user-declarations.md)、[`19b`](../steps/19b-user-commands.md)、[`19c`](../steps/19c-user-controls.md)
- 完整請求與回覆：[`runs/19-users/`](runs/19-users/)（`failed-oom-1/`、`failed-oom-2/` 是失敗的兩次請求）
- 題目與逐題結果：[`exercises/chapter27.md`](../exercises/chapter27.md)

## 範圍

第 27 章 8 題做 5 題。第 5、6 題（`su`）與第 8 題（`sudo`）要輸入密碼，而且 App 每個拼塊都是新的 shell，`su` 之後的拼塊不會用新的身分執行；使用者決定先不做，留到第 28 章需要 root 權限時再決定。

Claude 寫 5 題、核心的帳號名稱檢查（`ShellQuote.isValidUserName`，單元測試 1 個）、驗收工具 `vt-user-blocks` 與 UI 測試；inkling 新增 2 種拼塊（共 **65 種**），並替「登入的使用者」加上 `w`：

- 「我的帳號」：`whoami`，或 `id`（可以填帳號名稱，例如 `id valentina`）。
- 「新增帳號」：`/usr/sbin/useradd 名稱`（一般帳號的 PATH 沒有 `/usr/sbin`），執行前要確認。
- 「登入的使用者」：`who` 或 `w`；名稱從「登入的使用者（who）」改成「登入的使用者」。

## 開發過程（真實紀錄）

| 步驟 | 檔案 | 要求 | 輪次 | 耗時 | 產生 token | 讀入 token | 結果 |
|---|---|---|---|---|---|---|---|
| 19a | BlockKind、BlockOptions | 2 種拼塊的宣告、2 個選項 enum、改名 | 0 | 916.7 秒 | 10077 | 11098 | **編譯成功** |
| 19b | Block、BlockCommand | 3 個欄位與指令 | 0 | 1147.0 秒 | 12966 | 13791 | **編譯成功** |
| 19c | BlockControls | 選擇器、帳號名稱欄位與說明 | 0 | 1328.2 秒 | 13431 | 14742 | **編譯成功** |

3 個步驟都在第 0 輪編譯成功，共約 57 分鐘。

### GPU 記憶體不足（19c 失敗 2 次）

19c 只改 `BlockControls.swift` 1 個檔案，但連續 2 次在讀入 prompt 時失敗（HTTP 500，`[METAL] Insufficient Memory`），原始碼自動還原。第 2 次是在模型已經卸載、系統記憶體空出 89% 時重試，所以原因仍是 prompt 太長：`BlockControls.swift` 每一章都變大，這次的 prompt 是 50,077 bytes，第 25 章成功的 18c 是 47,888 bytes。

**【Claude 修正】**把 `BlockControls.swift` 的兩段子畫面（取代／修改檔案內容共用的 `sedControls`、尋找檔案的 `findControls`，約 4.9k bytes）原封不動搬到新檔 `BlockSubControls.swift`（只拿掉 `private`），確認 App 編譯成功後重跑，第 0 輪就成功（讀入 14742 token）。之後 `BlockControls.swift` 再變大時，同樣把獨立的子畫面搬出去。

## 審查與驗收找到的問題

| 步驟 | 問題 | 影響 | 處理 |
|---|---|---|---|
| 19a～19c | 重複 `// File:` 標頭 | 無 | Claude 刪除 |
| 19c | 改了規格沒提到的字串：「輸入文字」拆開參數的提示 `a\\ b` 變成 `a\\\\ b` | 畫面上的例子多一個反斜線 | Claude 改回原樣（和執行前的檔案比對，只剩規格要求的改動） |
| （Claude 自己） | 驗收工具預期 `w | grep -F -- tester`，但搜尋拼塊預設不分大小寫（`-i`） | 無 | 修正預期值 |
| （預期內） | `vt-filter-blocks` 檢查舊名稱「登入的使用者（who）」 | 無 | 依這一章的改名更新檢查 |

## 測試了什麼

- `vt-user-blocks`（**52 項**，全過）：拼塊重組 5 題逐字相同、在伺服器上執行；每種選項的指令與不能用的帳號名稱（大寫、`-` 開頭、`;`、`$( )`、空白、數字開頭）；分類、名稱、圖示、規則（新增帳號要確認、不能接過濾；我的帳號與 w 可以接過濾）；用 WorkspaceTabs 做完 5 題（第 2、3 題在第二個分頁開「終端機裝置」）；新增帳號先確認、取消不執行；最後確認伺服器上沒有建立 valentina。
- 回歸：其他 14 個 `-blocks` 驗收、`vt-blocks-probe` 106、`vt-local-probe` 19、`vt-model-probe`、`vt-exercises 8～21、23～27`（194 題）、單元測試 67/67、App `xcodebuild build-for-testing`，全過。

### 實機操作（UI 自動化 `Chapter27Tour`）

2026-12-28 經使用者同意後執行，通過（69 秒），截圖 119～123 逐張檢查，畫面正常。

| 截圖 | 內容 |
|---|---|
| 119 | 第 1 題：「我的帳號」選 whoami，輸出 tester |
| 120 | 第 4 題：選 id 後出現帳號名稱欄位與說明，輸出 `uid=1000(tester) gid=1000(tester) groups=1000(tester),0(root)` |
| 121 | 第 3 題：分頁 2 開「終端機裝置」，分頁 1 的「登入的使用者」選 w，列出 tester 與正在執行的 `sleep infinity` |
| 122 | 第 7 題：新增帳號執行前先確認（`/usr/sbin/useradd valentina`） |
| 123 | 第 7 題：一般帳號沒有權限，`useradd: Permission denied.`、結束碼 1 |

畫面上沒有操作的：第 2 題（who，第 19 章已截過）、`id valentina`。這些由 `vt-user-blocks` 驗收。

#### UI 自動化本身壞掉（環境問題，和這一章的程式無關）

第一次執行時，App 啟動後一直找不到視窗；連上一次 commit 的程式碼跑 12/22 通過的 `Chapter25Tour` 也一樣，重開機也沒有用。逐步排除：

1. 從 Xcode 畫面跑測試也失敗 → 不是終端機的問題。
2. 從 Xcode 直接執行 App（⌘R）視窗正常；加上測試用的 `-ApplePersistenceIgnoreState YES` 啟動也正常 → App 本身沒問題，問題在測試的「自動化模式」。
3. `automationmodetool` 顯示「This device requires user authentication to enable Automation Mode」：進入自動化模式要先驗證，但驗證畫面沒有顯示，App 的視窗就沒有被畫出來。
4. 使用者在另一個終端機視窗執行 `sudo automationmodetool enable-automationmode-without-authentication`（`!` 指令沒有終端機可以輸入密碼）。之後視窗出現，但打字事件逾時：使用者在第 2 步從 Xcode 開的 App 還在執行，兩個同名 App 搶鍵盤焦點。關掉後通過。

想恢復每次驗證：`sudo automationmodetool disable-automationmode-without-authentication`。

## 結論

- 規格逐行指定的小改動，inkling 都一次做對，但仍會順手改動規格沒提到的地方，要和執行前的檔案比對。
- 本機模型的限制是 prompt 長度，而且單一檔案也會長到超過上限；要控制每一步的檔案大小，不只是檔案數量。
