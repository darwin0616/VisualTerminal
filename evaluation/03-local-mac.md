# 階段 03：「這台 Mac」（用拼塊操作本機 zsh）

- 日期：2026-11-30
- 模型：inkling-2-mini（Ollama 0.40.17，think=minimal，seed 42，num_ctx 32768）
- 需求原文：[`steps/03-local-mac.md`](../steps/03-local-mac.md)；完整請求與回覆：[`runs/03-local-mac/`](runs/03-local-mac/)

## 背景與分工

使用者希望在 Mac 上開啟 VisualTerminal 時，也能直接操作這台 Mac 的終端機（zsh），不一定要 SSH 到遠端伺服器。

| 誰 | 做什麼 |
|---|---|
| **Claude** | 核心：新增 `CommandRunner` 協定（SSH 與本機共用的「執行一行指令」介面），讓 `SSHConnection` 符合它；新增 `LocalShell`（`/bin/zsh -l -c`，家目錄、即時輸出、停止時連同管線中的子程式一起結束）；7 個單元測試 |
| **inkling** | 畫面與狀態：連線畫面的「這台 Mac」選項、`SessionModel.connectLocal()`、`WorkspaceModel` 改用 `any CommandRunner`，並補上階段 02 漏做的「已連線／中斷連線」工具列 |

為什麼用 `zsh -l`（登入 shell）：從 Finder 開啟的 app 的 PATH 只有 `/usr/bin:/bin:…`，沒有 Homebrew 和 Docker Desktop 的路徑，所以 `docker` 會找不到。登入 shell 會讀取 `~/.zprofile`，Docker Desktop 和 Homebrew 都把路徑寫在這裡。單元測試 `loginShellLoadsProfilePath` 用最小 PATH 模擬從 Finder 開啟的情況，確認可以找到 `docker`。

## 要 inkling 做什麼

這一階段是**修改既有檔案**，不是從頭寫。限定只改 4 個檔案，其他檔案不要動。

| 檔案 | 要求 |
|---|---|
| `SessionModel.swift` | `connection` 改成 `(any CommandRunner)?`；新增 `connectLocal()`：連線中時不動作；設定 `LocalShell()`、清除錯誤、狀態改為已連線；不加進最近的伺服器、不改動表單欄位 |
| `ConnectView.swift` | 在「連線」按鈕和「最近的伺服器」之間加上「這台 Mac」區塊：圖示、說明「在這台 Mac 上執行（zsh）」、右側小字「不需要密碼」；永遠顯示；連線中時停用；加上 accessibilityIdentifier |
| `WorkspaceModel.swift` | 只把型別換成 `any CommandRunner` |
| `WorkspaceView.swift` | 最上方加工具列：本機或 SSH 圖示、「已連線：displayName」、「中斷連線」按鈕（若正在執行指令先停止）；下方接 Divider 和原本的工作區 |

## 開發過程（真實紀錄）

| 輪次 | 輸出的檔案 | 耗時 | 產生 token | 讀入 token | 結果 |
|---|---|---|---|---|---|
| 0 | 指定的 4 個檔案 | 379.6 秒 | 4056 | 11432 | **編譯成功** |
| 回饋 1 | WorkspaceView.swift | 159.1 秒 | 812 | 10893 | **編譯成功**（修正實機發現的工具列問題，見下方第 5 節） |

- 一次就編譯成功，不需要修正。讀入的 token 較多，因為請求附上了目前專案的全部 11 個檔案（約 900 行）。
- 只輸出要求的 4 個檔案，沒有改動其他檔案。差異（diff）共 +44／−12 行，全部都在需求範圍內。

## 測試了什麼

### 1. 程式碼審查（Claude 逐行比對 diff）

| 需求 | 結果 |
|---|---|
| `connection` 型別改成 `(any CommandRunner)?`，`connect()` 不用改也能編譯 | ✅ |
| `connectLocal()`：guard 連線中、LocalShell、清除錯誤、狀態改為已連線；沒有碰最近的伺服器與表單欄位 | ✅ 和規格逐行相同 |
| 「這台 Mac」區塊的位置（連線按鈕之下、最近的伺服器之上）、永遠顯示 | ✅ 放在 `if !recentServers.isEmpty` 之外 |
| 圖示、文字、次要顏色小字、寬度 420、borderless、連線中停用、accessibilityIdentifier | ✅（小字多加了 `.font(.caption)`，符合「小字」） |
| WorkspaceModel 只改型別 | ✅ 只改 2 行 |
| 工具列：`is LocalShell` 判斷圖示、displayName、中斷前先停止、identifier、padding、Divider | ✅ 「先停止」寫成 `if model?.isRunning == true { model?.stop() }`，比規格更嚴謹 |
| 沒有多做需求外的功能、沒有動其他檔案 | ✅ |

### 2. 功能驗證：本機 zsh（`vt-local-probe`，19 項）

用符號連結直接編譯 App 的 `SessionModel.swift`、`Blocks.swift`、`WorkspaceModel.swift`，在這台 Mac 上實際執行。

| # | 情境 | 預期 | 結果 |
|---|---|---|---|
| 1 | 連線中時呼叫 `connectLocal()` | 不動作 | ✅ |
| 2 | 呼叫 `connectLocal()` | 狀態變成已連線 | ✅ |
| 3 | | `connection` 是 `LocalShell` | ✅ |
| 4 | | 先前的錯誤訊息被清除 | ✅ |
| 5 | | 最近的伺服器沒有變動 | ✅ |
| 6 | | 表單的主機、Port、帳號、密碼都沒有被改動 | ✅ |
| 7 | | displayName 是「這台 Mac（ruankaiyan）」 | ✅ |
| 8 | 讀取檔案（路徑含空白）→ 搜尋 error | `Error one`、`error two` | ✅ |
| 9 | 搜尋 → 計算行數 | 2（BSD `wc` 會在前面補空白，結果仍正確） | ✅ |
| 10 | 搜尋字串含 `'; touch …; '` | 不會建立檔案（沒有發生指令注入） | ✅ |
| 11 | 取代 `a.b/c` → `&x` | BSD `sed` 下的特殊字元跳脫正確 | ✅ |
| 12 | 排序由大到小 → 前 1 行 | `ok` | ✅ |
| 13 | 容器清單 → 搜尋 vt-sshd | 登入 shell 找得到 `docker` | ✅ |
| 14 | `WorkspaceModel.loadContainers()` | 取得本機的 18 個容器 | ✅ |
| 15 | `run()` | 輸出正確、結束碼 0 | ✅ |
| 16 | 讀取 `/dev/urandom` → 搜尋（永遠不會結束）→ `stop()` | 顯示已停止 | ✅ |
| 17 | | 管線中的 `grep` 也被結束（停止前 2 個，停止後 0 個） | ✅ |
| 18 | 讀取不存在的檔案 | stderr 顯示 `No such file`，結束碼 1 | ✅ |
| 19 | `disconnect()` | 回到未連線，`connection` 是 nil | ✅ |

### 3. 回歸測試：SSH 沒有被改壞

型別改成 `any CommandRunner` 之後，重新執行前兩階段的驗證工具（測試 SSH 伺服器 127.0.0.1:2222）：

- `vt-model-probe`（階段 01 的 SessionModel 測試）：全部通過。
- `vt-blocks-probe`（階段 02 的指令組裝與工作區測試）：**51/51**。

> 小插曲：第一次執行時測試容器 vt-sshd 已經停止 3 天，驗證工具一直在等指紋確認而卡住。這是驗證工具的問題，不是 app 的問題；重新啟動容器後就全部通過。

### 4. Claude 的核心單元測試（`swift test`）

10 個測試（其中 LocalShell 新增 7 個）全部通過：stdout 與結束碼、stderr 與非 0 結束碼、管線、家目錄、最小 PATH 也找得到 docker、5 種刁鑽字串經過 ShellQuote 後原樣輸出、停止時整條管線都結束。

### 5. 實機操作（UI 自動化 + 截圖）

UI 測試 `LocalMacTour`：連線畫面點「這台 Mac」→ 工作區 → 加「搜尋 vt」並執行 → 中斷連線 → 改用 SSH 連到 127.0.0.1:2222 → 確認工具列 → 中斷連線。截圖存在 `~/Desktop/VisualTerminal-進度截圖/12~16`。

**第一次執行：發現 1 個問題（邏輯測試抓不到）**

| 問題 | 現象 | 原因 |
|---|---|---|
| 工具列和標題列重疊 | 「已連線：這台 Mac（ruankaiyan）」和紅黃綠按鈕、視窗標題疊在一起；**「中斷連線」點了沒有反應**，UI 測試卡在「沒有回到連線畫面」 | 新版 macOS 的視窗內容會延伸到標題列底下，inkling 把工具列做成 VStack 的第一列，結果按鈕落在標題列的拖曳區，點擊被當成拖曳視窗 |

說明：工具列的寫法是照我的需求做的（需求寫「`VStack` 最上面是工具列」），所以這次問題有一半要算在需求寫得不夠好。

**回饋 1 次**（[`steps/03b-toolbar-fix.md`](../steps/03b-toolbar-fix.md)）：只描述症狀，提示「改用 macOS 原生 `.toolbar`」，不直接給程式碼。inkling **159 秒一次編譯成功**，只改了 `WorkspaceView.swift`：狀態文字放在 `ToolbarItem(placement: .navigation)`，「中斷連線」放在 `.automatic`，identifier 和「先停止再中斷」的邏輯都保留。

**第二次執行：TEST SUCCEEDED**

| 截圖 | 確認 |
|---|---|
| 12-連線畫面多了「這台 Mac」 | 位置在「連線」按鈕和「最近的伺服器」之間，右邊有「不需要密碼」 ✅ |
| 13-這台 Mac 的工作區 | 標題列左側顯示「已連線：這台 Mac（ruankaiyan）」，右側是「中斷連線」，沒有重疊 ✅ |
| 14-在本機執行：容器清單→搜尋 vt | 本機 docker 輸出 `vt-sshd Up 11 minutes`，結束碼 0 ✅ |
| 15-中斷連線後回到連線畫面 | ✅ |
| 16-SSH 連線的工具列 | 顯示 `network` 圖示與「已連線：tester@127.0.0.1」 ✅（文字右側稍微被膠囊外框切到，屬於小瑕疵） |

仍然存在的舊問題：docker 輸出的 Tab 欄位在畫面上看起來像一個空白（`vt-sshd Up 11 minutes`），這次沒有處理。

## 結論

- 這是 inkling 第一次「修改既有程式」而不是從頭寫：**一次就編譯成功，邏輯驗證 19/19，SSH 回歸測試全過**。
- 實機操作發現 1 個介面問題（工具列和標題列重疊，導致「中斷連線」點不到），**回饋 1 次**就修好，而且改用的是 macOS 原生寫法。
- diff 精簡、範圍正確，沒有亂動其他檔案，表現比前兩階段更穩。原因之一是這次的需求寫得很具體（逐條列出位置、文字、identifier），改動量也小。
- 速度仍然是弱點：4 個小改動花了約 6 分 20 秒，修正又花了 2 分 40 秒。
- 這次也提醒我：邏輯測試再完整，還是要實機操作一次，版面和點擊的問題只有在畫面上才看得到。
