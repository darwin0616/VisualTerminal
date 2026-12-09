# 階段 05：檔案／文字拼塊與終端機分頁（以 linuxfun 第 9、10 章練習為驗收標準）

- 日期：2026-12-09
- 模型：inkling-2-mini（Ollama，think=minimal，seed 42，num_ctx 32768）
- 需求原文：[`steps/05a-file-blocks.md`](../steps/05a-file-blocks.md)、[`05b`](../steps/05b-workspace-tabs.md)、[`05c`](../steps/05c-tabs-views.md)、[`05d`](../steps/05d-file-editors.md)、回饋 [`05e`](../steps/05e-multiline-prompt.md)
- 完整請求與回覆：[`runs/05-file-blocks/`](runs/05-file-blocks/)
- 題目與逐題結果：[`exercises/chapter09.md`](../exercises/chapter09.md)、[`exercises/chapter10.md`](../exercises/chapter10.md)

## 背景與分工

第 9 章（working with files）15 題、第 10 章（working with file contents）12 題。需要檔案操作（file、wget、touch、cp、mv、rm、rename）、輸入文字、存到檔案（`>`、`>>`），還有第 10 章第 10 題「開第二個終端機跑 `tail -f`」。對於第二個終端機，使用者選擇了 **B：分頁**。

| 誰 | 做什麼 |
|---|---|
| **Claude** | 核心：`ShellQuote.glob`（萬用字元不加引號）、`ShellQuote.heredoc`（多行文字，結束記號避開內容）、SSH 執行後送出 stdin EOF（`more` 不再卡住）、停止時送 INT 訊號（遠端的 `tail -f` 真的結束）；練習題 27 題（含「第二個終端機」的 `.start`／`.stop` 步驟）；測試伺服器加上 file、wget、rename 與本機網站（課本的 wolf.jpg 已 404）；驗收工具 `vt-file-blocks`、UI 測試 `Chapter9_10Tour` |
| **inkling** | 9 種新拼塊與指令組裝、6 個分類、2 個 enum；工作區的「存到檔案」規則、刪除確認；`WorkspaceTabs` 分頁模型；分頁列與 ⌘T、紅色刪除標籤與確認、輸出不換行與停止按鈕；全部新拼塊的參數畫面 |

核心先用 `vt-exercises 9`、`vt-exercises 10` 驗證 27/27，再把工作交給 inkling。

## 要 inkling 做什麼

| 步驟 | 檔案 | 要求 |
|---|---|---|
| 05a | `Blocks.swift`（＋`PipelineEditorView.swift` 兩行） | 9 種新拼塊（輸入文字、存到檔案、檔案類型、下載、建立空檔、複製、搬移、刪除、批次改名）；讀取檔案改成多路徑＋7 種讀取方式；列出目錄的排序；逐字規定的指令組裝（ls 選項順序、`--` 規則、萬用字元、rename 的 regex 跳脫、touch -t 用本地時間）；管線規則（存到檔案只能在最後、heredoc 內容接在整條指令最後）；`pipelineIsWrite` |
| 05b | `WorkspaceModel.swift`、新檔 `WorkspaceTabs.swift` | 分頁 id／標題、存到檔案也要確認、`pendingIsDestructive`、存到檔案的加入與移動規則；`WorkspaceTabs`（新增、關閉、選取，號碼不重複使用，關閉執行中的分頁先停止） |
| 05c | 3 個畫面檔 | 分頁列（執行中綠點、目前位置、關閉、⌘T）、`.id(selectedID)` 切換、刪除的紅色標籤與「要永久刪除嗎？」、輸出不換行、執行中紀錄的停止按鈕 |
| 05d | `PipelineEditorView.swift` | 共用的路徑列表、所有新拼塊的參數畫面 |

05b 之後的規格只列出需要的 API，`--context` 只附要改的檔案，讀入的 token 都在 6,500 以下。

## 開發過程（真實紀錄）

| 步驟 | 輪次 | 輸出的檔案 | 耗時 | 產生 token | 讀入 token | 結果 |
|---|---|---|---|---|---|---|
| 05a | 0 | Blocks.swift | 1426.7 秒 | 16384（上限） | 12366 | 1 個錯誤（`switch` 沒有 `default`） |
| 05a | 1 | Blocks.swift | 1425.7 秒 | 16384（上限） | 8188 | 14 個錯誤 |
| 05a | 2 | Blocks.swift、WorkspaceModel.swift | 1235.0 秒 | 13829 | 14004 | 6 個錯誤 |
| 05a | 3 | 3 個檔案 | 741.1 秒 | 8525 | 11472 | 1 個錯誤 → **失敗，自動還原** |
| 05b | 0 | WorkspaceModel.swift、WorkspaceTabs.swift | 271.9 秒 | 3691 | 5007 | **編譯成功** |
| 05c | 0 | 3 個畫面檔 | 272.9 秒 | 3693 | 4890 | **編譯成功** |
| 05d | 0 | PipelineEditorView.swift | 421.8 秒 | 5652 | 6454 | **編譯成功** |
| 05e 回饋（第 1 次） | 0 | OutputLogView.swift | 165.2 秒 | — | — | 編譯成功，但修法錯（見下方） |
| 05e 回饋（第 2 次） | 0 | OutputLogView.swift | 142.2 秒 | — | — | **編譯成功，修好** |

### 05a 為什麼失敗、怎麼處理

- **第 0 輪其實幾乎是對的。** inkling 寫完整個 `Blocks.swift`（671 行）後，自己說「pipelineCommand 的邏輯很亂，重寫一次」，開始輸出第二份完整檔案，結果 token 用完，沒輸出 `PipelineEditorView.swift` 的那兩行（`default:` 與讀取檔案改用 `paths`）。開發工具取第一份，所以只剩「switch 不完整」1 個錯誤。
- **修正輪越修越糟。** 第 1 輪又用完 token、出現 14 個錯誤（`trimmingWhitespace` 這種不存在的方法）；第 3 輪雖然只剩 1 個錯誤，卻是靠**刪掉功能**換來的：把 `cd` 改成不執行、刪掉「包含已停止的容器」開關。這一版不能用。
- **處理：** 採用第 0 輪的 `Blocks.swift`，由 Claude 補上 inkling 沒輸出的兩行（`PipelineEditorView.swift` 的 `default:` 與 `pathsBinding(0)`，已加註解）。之後的邏輯驗收全部通過，不需要再改 inkling 的程式。
- **教訓：** 一步裡的程式量太大（新增約 240 行、規則很多），模型會在輸出時想重寫，撞到 16384 token 的上限。之後的 05b～05d 都小於 6,000 token，全部一次成功。

## 測試了什麼

### 1. 程式碼審查（Claude 逐檔閱讀 diff）

| 步驟 | 結果 |
|---|---|
| 05a | 舊功能沒有被改壞。**品質瑕疵：** `pipelineCommand` 有一段重複的組裝和一個空的 `else if` 分支（就是 inkling 自己想重寫的那段），行為正確 |
| 05b | 乾淨、完全照規格；`WorkspaceTabs` 64 行。拿掉了 Claude 04 時留的一行註解。**規格漏洞（Claude 的錯）：** 規格只寫「目標位置不能和存到檔案交換」，沒寫「存到檔案本身不能移動」，所以存到檔案可以上移到過濾前面。Claude 補 1 行並加註解，驗收加 1 項 |
| 05c | 照規格。**小偏差：** 分頁用 `onTapGesture` 而不是 `Button(.plain)`，滑鼠操作相同，但不能用鍵盤 Tab 選到 |
| 05d | 逐項照規格，路徑列表抽成共用函式，畫面和原本相同；下移按鈕在下一塊是存到檔案時停用 |

### 2. 拼塊驗收 `vt-file-blocks`（167 項）

| 區塊 | 內容 | 結果 |
|---|---|---|
| 1 | 用拼塊重組第 9、10 章 27 題，指令和核心的題目**逐字相同** | 27/27 |
| 2 | 用拼塊的操作在測試伺服器上做完 27 題，套用和核心相同的檢查（第 10 章第 10 題用兩個工作階段） | 27/27 |
| 3 | 指令組裝的邊界情況：`~` 與空白、`-` 開頭加 `--`、`$(id)`、萬用字元、多行文字的結束記號、`>>`、非網址、rename 的 regex 跳脫、ls 選項順序、沒填參數 → nil | 38/38 |
| 4 | 管線規則：存到檔案的位置、寫入／目錄操作後不能存檔、heredoc 在真的 shell 原樣輸入 | 12/12 |
| 5 | 分類：26 種、6 類、`isSink`／`isWrite`／`isSource`、每種都有名稱圖示說明 | 8/8 |
| 6、7 | **用 App 的 WorkspaceTabs 做完 27 題**；第 10 章第 10 題：`addTab()` → 分頁 2 執行 `tail -f` → 選回分頁 1 附加一行 → 分頁 2 的輸出即時出現新的一行 → `stop()` → 伺服器上的 tail 已結束 → 關閉分頁 | 16＋13 |
| 8 | 存到檔案的加入與移動規則（含 05b 規格漏洞的那一項）、刪除要確認且標為危險、取消後不執行 | 16/16 |
| 9 | 分頁：新增、各分頁目前位置獨立、關閉後選取哪一個、號碼不重複、關閉執行中的分頁先停止、最後一個不能關 | 10/10 |

### 3. 回歸測試

- 階段 04 `vt-exercise-blocks`：116/116。分類檢查改成「階段 04 的 17 種性質不變」（完整的 26 種在 `vt-file-blocks`）。
- 階段 02 `vt-blocks-probe`：67/67；階段 03 `vt-local-probe`：19/19；`vt-model-probe` 全過。讀取檔案改用 `paths`，這三個工具的舊寫法已配合修改。
- 核心 `vt-exercises 8／9／10`：18/18、15/15、12/12；單元測試 23/23。

### 4. 實機操作（UI 自動化 `Chapter9_10Tour`）

截圖 24～33：工作區（6 類與分頁列）→ 檔案類型 → 多行文字存到 count.txt（確認）→ 倒過來讀取 → 第 10 章第 10 題（⌘T 開分頁 2 跑 `tail -f`、分頁 1 附加、分頁 2 即時顯示、停止）→ 刪除拼塊與「要永久刪除嗎？」確認（清理）。

- 第一次執行：macOS 啟用 UI 自動化模式時需要輸入登入密碼，逾時失敗，等使用者授權後重跑。
- 測試腳本的問題（不是 App 的錯，已修正）：視窗只有 900×600，「存到檔案」的欄位在拼塊區的捲動範圍外，XCUITest 仍判斷為可點但點不到 → 改成比對欄位與捲動區的位置，先捲到可見再點；分頁的 accessibility 標記會套到內層元素，同一個標記有多個 → 用 `firstMatch`。
- 第 4 次執行通過（132 秒），10 張截圖都正確；第 10 章第 10 題在畫面上可看到分頁 2 的綠點、`tail -f` 即時顯示新的一行、停止後伺服器上沒有殘留的 tail，清理後家目錄沒有殘留檔案。
- **畫面發現的問題：** 輸出紀錄裡多行指令（heredoc）的提示字元 `~` 垂直置中，跑到第三行旁邊（`HStack` 預設置中對齊）。單行指令看不出來，所以邏輯驗收抓不到。
- **回饋 05e（只給症狀與事實）：**
  - 第 1 次：inkling 只把指令改成寫死的 `Text("~ $ " + entry.command)`，原本置中的 `~` 沒拿掉（變成兩個 `~`），在 `/etc` 也會顯示錯。Claude 審查 diff 發現，還原後補充「第一次修正的結果」與「目前位置用 `entry.directory`」再回饋。
  - 第 2 次：inkling 改成把目前位置與指令組成同一個 `AttributedString`（各自保留顏色），正確；重拍截圖 29 確認。

## 結論

- 05b、05c、05d **都在第 0 輪編譯成功**；UI 測試發現 1 個顯示問題，回饋 2 次修好（第 1 次修法錯），驗收 167/167；第 9、10 章 27 題都能用拼塊完成，第 10 章第 10 題能用兩個分頁完成。
- 05a 是第一次**完全失敗**的步驟：規模太大時模型會想在輸出途中重寫而撞到 token 上限，修正輪還會用刪功能來消錯誤。第 0 輪的程式本身品質不錯，只差兩行。
- Claude 的規格漏洞 1 處（存到檔案本身可以移動），只有在寫驗收時逐條推敲規則才發現。
- 時間：05a 約 80 分鐘（4 輪），05b～05d 共約 16 分鐘。
