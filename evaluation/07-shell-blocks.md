# 階段 07：Shell 設定拼塊與鍵盤輸入（以 linuxfun 第 12 章練習為驗收標準）

- 日期：2026-12-15
- 模型：inkling-2-mini（Ollama，think=minimal，seed 42，num_ctx 32768）
- 需求原文：[`steps/07a-shell-kinds.md`](../steps/07a-shell-kinds.md)、[`07b`](../steps/07b-shell-block.md)、[`07c`](../steps/07c-shell-commands.md)、[`07d`](../steps/07d-shell-model.md)、[`07e`](../steps/07e-shell-editors.md)、[`07f`](../steps/07f-input-field.md)、回饋 [`07g`](../steps/07g-log-autoscroll.md)
- 完整請求與回覆：[`runs/07-shell-blocks/`](runs/07-shell-blocks/)（`07a-failed-context` 是 Claude 傳錯參數的那一次）
- 題目與逐題結果：[`exercises/chapter12.md`](../exercises/chapter12.md)

## 背景與分工

第 12 章（commands and arguments）18 題：參數怎麼拆、`type`／`which`、`alias`、`set -x`、`echo -n`／`-e`、`rm -i`。難處有兩個：

1. **每次執行都是新的 `bash -c`**，`alias` 和 `set -x` 不會留到下一個指令。使用者選擇「App 記住、每次補上」：ShellSession 記住別名與 trace，每個指令前面補上 `shopt -s expand_aliases`、`alias …`、`set -x`（zsh 要用 `eval`，因為 `zsh -c` 會先解析整串）。
2. **`rm -i` 會詢問**。使用者選擇「執行中可輸入回答」：指令執行時，輸出紀錄下方出現輸入欄，回答送到指令的 stdin。

| 誰 | 做什麼 |
|---|---|
| **Claude** | 核心：ShellSession 的別名、trace、shell 種類偵測（bash／zsh）、`run(_:input:)`（SSH 寫入 channel 後送 EOF；本機用 Pipe），9 個單元測試；練習框架 `.alias`／`.unalias`／`.trace`／`.runWithInput`；第 12 章 19 題（第 7 題分成 7a、7b）；**把 PipelineEditorView 拆成 3 個檔案**（只搬移）；驗收工具 `vt-shell-blocks` |
| **inkling** | 4 種新拼塊與「Shell 設定」分類的宣告、9 個欄位、指令組裝、工作區處理別名／trace／鍵盤輸入、參數畫面、輸入欄 |

核心先用 `vt-exercises 12` 驗證 19/19（第一次就全過），再把工作交給 inkling。

## 為什麼先拆檔案

`PipelineEditorView.swift` 已經 381 行（參數畫面全部在裡面），07e 要再加 4 種畫面，整檔輸出會接近 16384 token 的上限。Claude 先把它拆成 3 個檔案，**只搬移、不改行為**（`BlockCard` 和它的小工具從 `private` 改成 internal）：

| 檔案 | 內容 | 行數 |
|---|---|---|
| `PipelineEditorView.swift` | 管線編輯區 | 45 |
| `BlockCard.swift` | 一張拼塊卡片與共用的 binding 小工具 | 142 |
| `BlockControls.swift` | 各種拼塊的參數畫面 | 247 |

拆完 App 編譯成功。為了讓 07a 只改宣告也能編譯，Claude 在 `BlockCommand`、`BlockControls`、`WorkspaceModel` 的 `switch` 各加一行暫時的 `default`（加註解，由 07c、07e、07d 拿掉，最後已全部拿掉）。

## 要 inkling 做什麼

| 步驟 | 檔案 | 要求 |
|---|---|---|
| 07a | BlockKind、BlockOptions | 分類「Shell 設定」；拆解參數、指令類型（說明類）、別名、顯示展開（Shell 設定）；`isSession`；`DirectoryAction` 加 alias／unalias／trace；`CommandTypeMode`、`AliasMode` |
| 07b | Block、Pipeline | 9 個欄位；別名建立／移除與 trace 是工作階段操作；工作階段拼塊只能單獨使用；`pipelineAcceptsInput` |
| 07c | BlockCommand | 逐字規定：echo 的 `/bin/echo`、`-n`、`-e`；`rm -i`／`-ri`；`printf '[%s]\n' …`（不能含 `` ` `` `$(` `;` `\|` `&` `<` `>` 換行）；`type`／`type -a`／`which`；`alias`、`alias 名稱`、執行別名 |
| 07d | WorkspaceModel | 加入規則、3 種新操作、同步別名與 trace、用 input stream 執行、`sendInput`／`endInput` |
| 07e | BlockControls | 4 種參數畫面、輸入文字的 3 個選項、刪除的 `-i`／`-f` 互斥 |
| 07f | OutputLogView | 執行中的輸入欄（Return 送出、結束輸入 Ctrl-D、自動取得焦點） |
| 07g 回饋 | OutputLogView | 輸出紀錄在新的一筆、結束碼、輸入欄出現時都要捲到最下面 |

## 開發過程（真實紀錄）

| 步驟 | 輪次 | 輸出的檔案 | 耗時 | 產生 token | 讀入 token | 結果 |
|---|---|---|---|---|---|---|
| 07a（第一次） | 0～3 | 無 | 4169 秒 | 1493／16384×3 | 2254／12306 | **失敗：Claude 傳錯參數** |
| 07a | 0 | 2 個檔案 | 303.6 秒 | 3993 | 5546 | **編譯成功** |
| 07b | 0 | 2 個檔案 | 207.3 秒 | 2866 | 4536 | **編譯成功** |
| 07c | 0 | BlockCommand.swift | 307.5 秒 | 4033 | 5796 | **編譯成功** |
| 07d | 0 | WorkspaceModel.swift | 252.6 秒 | 3338 | 5504 | **編譯成功** |
| 07e | 0 | BlockControls.swift | 489.1 秒 | 5834 | 8600 | **編譯成功** |
| 07f | 0 | OutputLogView.swift | 105.3 秒 | 1274 | 2658 | **編譯成功** |
| 07g 回饋 | 0 | OutputLogView.swift | 112.3 秒 | 1382 | 2772 | **編譯成功** |

6 個步驟和 1 次回饋都在第 0 輪編譯成功，共約 30 分鐘。

**第一次 07a 失敗是 Claude 的錯：** `--context` 只認檔名（`BlockKind.swift`），Claude 卻傳了 `App/VisualTerminal/BlockKind.swift`，所以 prompt 裡「目前專案的檔案」是空的。inkling 第 0 輪的回應很合理：說明沒有原本的檔案、不肯憑空捏造 29 個 case，只列出要加的片段，並請使用者貼上原檔。之後 3 輪修正都產生到 16384 token 上限、沒有輸出檔案，白白花了約 70 分鐘。改用檔名重跑就一次成功。

## 測試了什麼

### 1. 程式碼審查（Claude 逐檔閱讀 diff）

| 步驟 | 結果 |
|---|---|
| 07a | 完全照規格；檔案開頭多一行重複的 `// File:`（Claude 刪掉） |
| 07b | 完全照規格；`pipelineAction` 拿掉 `isNavigation` 判斷，一般拼塊的 `directoryAction` 本來就是 nil，行為正確；同樣多一行 `// File:` |
| 07c | 完全照規格，拿掉暫時的 default |
| 07d | 完全照規格：input stream 在 Task 之前建立、`stop()` 與 `finish()` 先結束輸入 |
| 07e | 完全照規格：`-i`／`-f` 用自訂 Binding 互斥、多行文字時停用 echo 選項；多一行 `// File:` |
| 07f | 完全照規格 |
| 07g | 新增 `scrollToLast`，另外監看最後一筆的 `id`、`running` 與 `acceptsInput`，完全照規格 |

### 2. 拼塊驗收 `vt-shell-blocks`（147 項，第一次就全過）

| 區塊 | 內容 | 結果 |
|---|---|---|
| 1 | 用拼塊重組第 12 章 19 題，操作和題目**逐字相同** | 19/19 |
| 2 | 用拼塊的操作在測試伺服器上做完 19 題（`rm -i` 回答 y） | 19/19 |
| 3 | 邊界情況：echo 的選項組合、多行仍用 cat；`rm -i`／`-ri`、`-i` 優先於 `-f`；拆解參數擋下 `` ` `` `$(` `;` `\|` `&` `&&` `>` `<` 換行、變數和萬用字元可以；指令類型的引號、`-` 開頭；別名名稱不合法、內容有單引號、內容空白或換行；trace 開關；預設值 | 50/50 |
| 4 | 管線規則：工作階段拼塊不能接任何東西、`pipelineAction`、`pipelineAcceptsInput` | 11/11 |
| 5 | 分類：33 種、新的 4 種在最後、「Shell 設定」、兩個選項 enum | 10/10 |
| 6 | **用 App 的 WorkspaceTabs 做完 19 題**：等輸出出現 `? ` 再呼叫 `sendInput("y")`；別名建立後下一個指令能用、`set -x` 的 `+ echo Antwerp` 出現在 stderr、unalias 後結束碼 127 | 19/19 |
| 7 | 鍵盤輸入（別名 `echoback='cat'`）：送出的字會顯示在紀錄、cat 會等到結束輸入、結束後再送會被忽略、停止會結束輸入、一般指令不開輸入、`rm -i` 回答 n 不刪除 | 9/9 |
| 8 | 加入規則：別名和顯示展開只能單獨使用；拆解參數可以接過濾；名稱不合法或有 `;` 時不能執行 | 10/10 |

跑完後測試伺服器家目錄只剩預設的 3 個檔案。

### 3. 回歸測試

- 新增 4 種拼塊後，3 個舊驗收工具寫死了總數或分類順序，Claude 把它們改成只檢查自己那一階段（和階段 05、06 的做法相同）：`vt-device-blocks` 只看前 29 種、`vt-file-blocks` 只看前 6 個分類、`vt-exercise-blocks` 不再要求最後一個分類是「說明」。
- `vt-device-blocks` 89/89、`vt-file-blocks` 167/167、`vt-exercise-blocks` 116/116、`vt-blocks-probe` 74/74、`vt-local-probe` 19/19、`vt-model-probe` 全過。
- set -x 修正（見下方第 5 節）後重跑：單元測試 38/38、`vt-exercises 12` 19/19（第 9 題改成檢查 `+ echo Antwerp` 必須排在 `Antwerp` 前面）、`vt-shell-blocks` 147/147。
- 核心 `vt-exercises 8～12`：18/18、15/15、12/12、14/14、19/19；單元測試 38/38；App `xcodebuild` 成功。

### 4. Claude 的錯誤

| 問題 | 發現方式 | 處理 |
|---|---|---|
| `--context` 傳了路徑而不是檔名，inkling 沒拿到原本的檔案，浪費約 70 分鐘 | 07a 失敗，看回覆內容發現 | 改用檔名重跑，一次成功 |
| 單元測試預期 `cd -- '/home/tester'`、`eval 'city'`，但 `ShellQuote.quote` 對安全字串不加引號 | 單元測試失敗 | 改測試的預期值 |
| set -x 的追蹤印在 stderr，經 SSH 和 stdout 是兩條管道，畫面上變成先 `Antwerp` 才 `+ echo Antwerp`（和課本、真正的終端機相反）；核心檢查只用 `contains`，沒抓到順序 | UI 截圖 45 | bash 改成 `exec 3>&1; BASH_XTRACEFD=3`：追蹤寫到 stdout 的副本，順序正確，而且 fd 3 不受管線影響，`+` 行不會流進下一個指令（伺服器上實測 `city \| tr a-z A-Z`）。macOS 內建 bash 3.2 沒有 `BASH_XTRACEFD`，維持 stderr；zsh 也維持 stderr |

### 5. 實機操作（UI 自動化 `Chapter12Tour`）

截圖 42～49：拆解參數 → `type -a echo` → 建立別名 city → set -x 後執行 city → `echo -e` → `rm -i` 的輸入欄 → 回答 y → 移除別名後列出全部。

- 第一次執行測試通過，但看截圖發現 2 個問題：
  1. 截圖 45 的 `+ echo Antwerp` 排在 `Antwerp` 後面：**Claude 核心的問題**，修法見上表。
  2. 截圖 49 看不到最後執行的 `alias`：輸出紀錄只在「最後一筆的輸出文字」改變時捲動，`unalias` 和 `alias` 的輸出都是空的，值沒變所以不捲（階段 02 就有的寫法）。回饋 07g 一次修好。
- 第二次執行通過，8 張截圖都正確：參數一行一個 `[ ]`；`echo is a shell builtin` 等 3 行；建立別名後面板列出 `alias city='echo Antwerp'`；`+ echo Antwerp` 在 `Antwerp` 前面；`4+4 =8`、`10+14 =24` 用 tab 對齊；`rm -i` 執行中顯示「rm: remove regular empty file 'testfile'?」、下方有輸入欄並取得焦點、按鈕變成「停止」；回答 y 後紀錄顯示 `? y`、結束碼 0、輸入欄消失；最後的 `alias` 也捲到看得見。跑完後伺服器家目錄只剩預設的 3 個檔案。

## 結論

- 6 個步驟和 1 次回饋**全部第 0 輪編譯成功**，驗收 147/147 第一次就全過，第 12 章 18 題都能用拼塊完成，包括需要互動回答的 `rm -i`。
- 每一步只給 1～2 個小檔案、輸出都在 6,000 token 以下，延續了階段 06 的效果。
- 唯一的失敗來自 Claude 傳錯工具參數；inkling 在沒有原檔時拒絕捏造，是正確的行為。
- 截圖再次抓到驗收工具沒抓到的問題：一個是 Claude 核心的輸出順序（檢查寫得不夠嚴），一個是舊的自動捲動條件。
