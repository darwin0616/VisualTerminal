# 階段 04：目錄與說明拼塊（以 linuxfun 第 8 章練習為驗收標準）

- 日期：2026-12-01
- 模型：inkling-2-mini（Ollama 0.40.17，think=minimal，seed 42，num_ctx 32768）
- 需求原文：[`steps/04a-directory-blocks.md`](../steps/04a-directory-blocks.md)、[`04b`](../steps/04b-workspace-session.md)、[`04c`](../steps/04c-directory-views.md)、回饋 [`04d`](../steps/04d-cwd-refresh.md)
- 完整請求與回覆：[`runs/04-directory-blocks/`](runs/04-directory-blocks/)
- 題目與逐題結果：[`exercises/chapter08.md`](../exercises/chapter08.md)

## 背景與分工

使用者決定以 *Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）的練習題當作 VisualTerminal 的驗收標準。第 7 章（man pages）沒有練習題，第 8 章（working with directories）有 18 題。原本的 10 種拼塊（docker、檔案、過濾）一題都做不了。

| 誰 | 做什麼 |
|---|---|
| **Claude** | 核心：`ShellSession`（記住目前位置，讓 cd 延續到之後的指令；cd -；pushd/popd 堆疊）、`ShellQuote.path`（`~` 不加引號）、9 個單元測試；練習題模組 `VisualTerminalExercises`（18 題的題目、操作、檢查）與 `vt-exercises`；測試伺服器改成 Debian＋man pages＋/boot/grub；驗收工具 `vt-exercise-blocks`、UI 測試 `Chapter8Tour` |
| **inkling** | 7 種新拼塊與指令組裝、工作區模型（目前位置、目錄操作、寫入確認）、畫面（4 個分類的面板、參數編輯、工具列目前位置、確認對話框、終端機式提示字元） |

核心先用 `vt-exercises` 驗證 18/18，再把工作交給 inkling。

## 為什麼拆成 4 步

階段 02 一次交出整個工作區，修正輪的上下文太大，結果 Ollama 記憶體不足。這次拆成「邏輯 → 模型 → 畫面」：前兩步不碰畫面，可以直接用程式逐題驗收。

## 要 inkling 做什麼

| 步驟 | 檔案 | 要求 |
|---|---|---|
| 04a | `Blocks.swift`（＋`PipelineEditorView.swift` 只加一行 `default`） | 7 種新拼塊：目前位置、列出目錄、切換目錄、目錄堆疊、建立目錄、刪除空目錄、說明文件；`BlockCategory` 4 類；`isNavigation`／`isWrite`；新欄位與 3 個 enum；逐字規定的指令組裝（ls 選項依 a、l、h 順序合併、`--` 規則、`ShellQuote.path`、man 的 4 種模式與章節）；`DirectoryAction`、`displayCommand`；`pipelineCommand`／`pipelineAction`／`pipelineDisplay` |
| 04b | `WorkspaceModel.swift` | 接上 `ShellSession`：`start()`、`cwdDisplay`、`canRun`；目錄操作寫入紀錄；寫入拼塊要先確認（`pendingConfirmation`／`confirmRun`／`cancelConfirmation`）；加入拼塊的規則；紀錄保留執行時的位置 |
| 04c | 4 個畫面檔 | 依分類分 4 區並可捲動的面板、黃色「寫入」標籤、7 種參數畫面（多路徑列表、分段選擇器、man 章節）、工具列「目前位置」、寫入確認對話框、`~ $ ls` 提示字元 |

## 開發過程（真實紀錄）

| 步驟 | 輪次 | 輸出的檔案 | 耗時 | 產生 token | 讀入 token | 結果 |
|---|---|---|---|---|---|---|
| 04a | 0 | Blocks.swift、PipelineEditorView.swift | 850.9 秒 | 9355 | 13425 | **編譯成功** |
| 04b | 0 | WorkspaceModel.swift | 355.6 秒 | 3221 | 14668 | **編譯成功** |
| 04c | 0 | 4 個畫面檔 | 724.3 秒 | 5634 | 16119 | **編譯成功** |
| 04d 回饋 | 0 | WorkspaceModel.swift | 260.1 秒 | 2713 | 4648 | **編譯成功**（前兩次因 Ollama 記憶體不足失敗，見下方） |

三個步驟都在第 0 輪就編譯成功，沒有任何編譯錯誤。

### 工具與環境問題（不是 inkling 的錯）

- **Ollama／MLX 記憶體不足（2 次）：** 04c 完成後專案變大，開發工具把**全部檔案**附進請求，讀入的 token 超過 1.6 萬。模型本身佔 22 GB，GPU 可用約 24.5 GB，結果 Metal command buffer 失敗，回傳 HTTP 500。開發工具已自動還原原始碼。
- **處理方式：** `tools/ai_dev.py` 新增 `--context`，只附上需要的檔案。04d 只附 `WorkspaceModel.swift` 和 `WorkspaceView.swift`，讀入的 token 降到 4648，成功完成。之後的階段一律指定 context。

## 測試了什麼

### 1. 程式碼審查（Claude 逐檔閱讀 diff）

| 步驟 | 結果 |
|---|---|
| 04a | 全部照規格。**小瑕疵：** 規格寫「原本的不要改」，但 inkling 把舊函式 `escapeFind` 的字元集合 `"\\/.*[]^$"` 改成 `"\\\\/.*[]^$"`，集合中多了一個重複的反斜線，行為完全相同（sed 特殊字元的實測都通過） |
| 04b | 結構乾淨：目錄操作與 shell 指令分成兩個 private 函式，`confirmRun` 和 `run` 共用執行函式。停止時進行中的 cd 不會被中斷，但 cd 只需要一瞬間，原本的寫法也一樣 |
| 04c | 全部照規格；多路徑列表只剩一列時停用刪除，存取路徑有越界保護；分段選擇器只在「指定路徑」時顯示欄位 |
| 04d | 把 `cwdDisplay` 從計算屬性改成 SwiftUI 會追蹤的儲存屬性，在 `start()` 與每次目錄操作後更新（放在 do/catch 之後，成功或失敗都會更新）。正確，只改了 4 行 |

### 2. 拼塊驗收 `vt-exercise-blocks`（116 項）

| 區塊 | 內容 | 結果 |
|---|---|---|
| 1 | 用拼塊重組第 8 章 18 題，指令和題目**逐字相同**，畫面預覽（`pipelineDisplay`）也相同 | 18/18 |
| 2 | 用這些拼塊的操作在測試伺服器上做完 18 題，套用和核心相同的檢查 | 18/18 |
| 3 | 指令組裝的邊界情況：空路徑、頭尾空白、`-` 開頭的路徑加 `--`、含空白、`$(id)`、man 章節超出範圍、4 種 man 模式、沒填參數 | 18/18 |
| 4 | 目錄操作的動作與顯示（cd -、去空白、沒填 → nil、`cd ~/'a b'`） | 10/10 |
| 5 | 管線規則：寫入拼塊不可接過濾、目錄操作只能單獨使用、兩個資料來源 → nil | 9/9 |
| 6 | 分類：17 種拼塊、4 類、旗標、每種都有名稱、圖示、說明 | 7/7 |
| 7 | **用 App 的 WorkspaceModel 做完 18 題**：設定拼塊 → 執行 → 寫入時先等待確認再 `confirmRun()`；比對每筆紀錄的指令、執行時的位置、cd 的輸出 | 21/21 |
| 8 | 取消確認（不執行、不加紀錄、伺服器上沒有目錄）、cd 失敗（結束碼 1、位置不變）、popd 空堆疊、加入拼塊的 9 條規則、停止後可再執行 | 15/15 |

### 3. 回歸測試

- 階段 02 `vt-blocks-probe`：58/58。其中一項舊檢查「資料來源恰好 3 種」配合本階段改成 8 種。
- 階段 03 `vt-local-probe`（這台 Mac）：19/19。
- 核心 `vt-exercises 8`：18/18；單元測試 19/19。

### 4. Claude 的規格錯誤（2 處）

| 問題 | 發現方式 | 處理 |
|---|---|---|
| 04b 規格把「加入資料來源」寫成「整條換掉」，和階段 02 的「只換第一塊、保留後面的過濾」不同，inkling 照規格寫 | 階段 02 回歸測試當掉（Index out of range） | 錯在規格，只需改 3 行，由 Claude 直接修正並加上註解，驗收再加一項 |
| 04b 規格指定 `cwdDisplay` 直接讀 `shell?.displayCwd`，但 `ShellSession` 不是 `@Observable`，畫面不會更新 | **只有 UI 測試抓得到**：邏輯驗收讀到的值永遠正確，畫面上的工具列卻慢一步 | 當成 1 次回饋交給 inkling（04d），只描述症狀與事實，不給解法，inkling 自己找出正確的修法 |

### 5. 實機操作（UI 自動化 `Chapter8Tour`）

在畫面上用滑鼠操作第 2、13、14、18 題：連線 → 切換目錄 /etc → 列出目錄 -lh /boot → 建立目錄 ~/testdir（確認對話框）→ pushd /lib → 說明文件 bash → 搜尋 pushd → 刪除空目錄（清理）。

- **第一輪（04c 之後）：** 發現工具列「目前位置」慢一步（見上表）。另外測試腳本有 3 個問題，都已修正：輔助函式取名 `run()` 和 XCTest 內建的 `run()` 衝突；工具列元素的文字放在 `value` 不是 `label`；搜尋欄位在捲動範圍外。
- **04d 修正後：** 待重跑。macOS 啟用 UI 自動化模式時要求輸入登入密碼，使用者當時離開，所以先等使用者回來。

## 結論

- inkling 3 個步驟**都在第 0 輪編譯成功**，共寫了約 1,200 行。邏輯驗收 116/116，第 8 章 18 題全部能用拼塊完成。
- **功能回饋 1 次**（工具列不會即時更新），而且根源是 Claude 的規格。inkling 只拿到症狀和「ShellSession 不是 @Observable」這個事實，就自己找到正確的修法。
- 規格寫得越具體（逐字列出指令、逐條列出規則），inkling 的正確率越高；剩下的錯誤大多來自規格本身。
- 拆成小步驟很有效，可以逐步驗收。專案變大後，必須限制附上的檔案，否則 22 GB 的模型在 32 GB 的 Mac 上會記憶體不足。
- 速度：4 步共約 36 分鐘，其中最大的 04a 約 14 分鐘。
