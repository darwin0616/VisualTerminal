# 階段 06：dd、od、終端機裝置拼塊（以 linuxfun 第 11 章練習為驗收標準）

- 日期：2026-12-14
- 模型：inkling-2-mini（Ollama，think=minimal，seed 42，num_ctx 32768）
- 需求原文：[`steps/06a-device-kinds.md`](../steps/06a-device-kinds.md)、[`06b`](../steps/06b-device-commands.md)、[`06c`](../steps/06c-terminal-model.md)、[`06d`](../steps/06d-device-editors.md)、回饋 [`06e`](../steps/06e-number-fields.md)
- 完整請求與回覆：[`runs/06-device-blocks/`](runs/06-device-blocks/)
- 題目與逐題結果：[`exercises/chapter11.md`](../exercises/chapter11.md)

## 背景與分工

第 11 章（the Linux file tree）14 題。大部分用現有拼塊就能做；需要新增 `dd`、`od`，以及第 13 題「開兩個終端機、`who am i`、從一個 `echo` 到另一個」需要**終端機裝置（pty）**。使用者選擇加上 pty 支援，並同意重建測試伺服器容器。

| 誰 | 做什麼 |
|---|---|
| **Claude** | 核心：`CommandRunner.runInTerminal`（SSH 先要 pty 再執行、不送 EOF、`\r\n` 換回 `\n`）、`ShellQuote.operand`（`dd` 的 `if=`／`of=`，`~` 寫成 `"$HOME"`）、6 個單元測試；練習框架 `.mayFail`／`.startTerminal`／`.runWithSecondTTY`；第 11 章 14 題；測試伺服器（block 裝置、`/proc` 不遮蔽、5 個管理工具、`/run/utmp`）；**把 671 行的 `Blocks.swift` 拆成 5 個檔案**；驗收工具 `vt-device-blocks`、UI 測試 `Chapter11Tour` |
| **inkling** | 3 種新拼塊的宣告、指令組裝與管線規則、工作區用 pty 執行終端機裝置、參數畫面、回饋（可以直接輸入數字） |

核心先用 `vt-exercises 11` 驗證 14/14，再把工作交給 inkling。

## 為什麼先拆檔案

階段 05 的 05a 失敗，原因是 inkling 必須輸出整個 `Blocks.swift`（671 行），撞到 16384 token 的輸出上限。之後每一章都會再加拼塊，所以先由 Claude 把它依結構拆成 5 個檔案，**只搬移、不改行為**（唯一的修改：`cleanedPaths` 從 `private` 改成 internal，因為指令組裝搬到另一個檔案的 extension）：

| 檔案 | 內容 | 行數 |
|---|---|---|
| `BlockKind.swift` | 分類、種類、名稱、圖示、說明、性質 | 162 |
| `BlockOptions.swift` | 參數用的選項 enum | 109 |
| `Block.swift` | 拼塊的欄位、init、顯示用的指令 | 110 |
| `BlockCommand.swift` | 組 shell 指令 | 211 |
| `Pipeline.swift` | 管線規則 | 93 |

拆完後 App 編譯成功，4 個驗收工具全部通過（167、116、67、19）。為了讓 06a 只改宣告也能編譯，Claude 先在 `BlockCommand` 與 `PipelineEditorView` 的 `switch` 各加一行暫時的 `default`（加註解，由 06b、06d 拿掉）。

## 要 inkling 做什麼

| 步驟 | 檔案 | 要求 |
|---|---|---|
| 06a | BlockKind、BlockOptions、Block | 3 種新拼塊（複製位元組 dd、位元組內容 od、終端機裝置）的分類與性質、`isTerminal`、`ByteFormat`、4 個新欄位、dd 預設次數 1 |
| 06b | BlockCommand、Pipeline | 逐字規定的 3 種指令（dd 不寫入 `/dev/`、od 的格式與 `--`、`tty; who am i; sleep infinity`）；終端機裝置只能單獨使用、`pipelineIsTerminal` |
| 06c | WorkspaceModel | 加入規則（終端機裝置單獨使用）、用 `runInTerminal` 執行 |
| 06d | PipelineEditorView | 3 種參數畫面、拿掉暫時的 default |
| 06e 回饋 | PipelineEditorView | 區塊大小、次數要能直接輸入數字 |

## 開發過程（真實紀錄）

| 步驟 | 輪次 | 輸出的檔案 | 耗時 | 產生 token | 讀入 token | 結果 |
|---|---|---|---|---|---|---|
| 06a | 0 | 3 個檔案 | 341.1 秒 | 4420 | 5980 | **編譯成功** |
| 06b | 0 | 2 個檔案 | 281.6 秒 | 4252 | 6347 | **編譯成功** |
| 06c | 0 | WorkspaceModel.swift | 190.2 秒 | 2948 | 4499 | **編譯成功** |
| 06d | 0 | PipelineEditorView.swift | 413.4 秒 | 5604 | 7125 | **編譯成功** |
| 06e 回饋 | 0 | PipelineEditorView.swift | 481.5 秒 | 6448 | 7023 | **編譯成功** |

5 個步驟都在第 0 輪編譯成功，每一步輸出都在 6,500 token 以下，共約 28 分鐘。對照 05a（同樣是新增拼塊，4 輪 80 分鐘仍失敗），拆檔案的效果很明顯。

## 測試了什麼

### 1. 程式碼審查（Claude 逐檔閱讀 diff）

| 步驟 | 結果 |
|---|---|
| 06a | 完全照規格，只多了每個檔案開頭的 `// File:` 註解 |
| 06b | 3 種指令與管線規則完全照規格。**小瑕疵：** 把原本 rename 跳脫用的兩個字串 `"\\/.*…"` 改成 `"\\\\/.*…"`（字元集合多一個重複的反斜線，行為相同；階段 04 也發生過同樣的事），驗收的 rename 檢查都通過 |
| 06c | 只改了規格列出的 6 處 |
| 06d | 完全照規格 |
| 06e | 新增 `intFieldBinding`：只取數字、夾在範圍內，空白或非數字時不改值；輸入框與 Stepper 並排，加上指定的 identifier |

### 2. 拼塊驗收 `vt-device-blocks`（89 項）

| 區塊 | 內容 | 結果 |
|---|---|---|
| 1 | 用拼塊重組第 11 章 14 題，指令和題目**逐字相同** | 14/14 |
| 2 | 用拼塊的操作在測試伺服器上做完 14 題（第 13 題用 pty 的第二個終端機） | 14/14 |
| 3 | 邊界情況：dd 沒填、次數或區塊 0、`~` 寫成 `"$HOME"`、惡意字串、不寫入 `/dev/sda`、`/dev/null`；od 三種格式、`--`、萬用字元；終端機裝置保持開啟與否 | 21/21 |
| 4 | 管線規則：od 可接過濾與存檔、終端機裝置不能接任何東西、dd 不能接、第 13 題的 `echo Hello > /dev/pts/0` | 10/10 |
| 5 | 分類：29 種、檔案類 9 種、`isTerminal`、`ByteFormat` | 8/8 |
| 6 | **用 App 的 WorkspaceTabs 做完 14 題**；第 13 題：分頁 2 執行終端機裝置（不需確認、保持開啟）→ 從輸出讀出 `/dev/pts/N` → 分頁 1 用「輸入文字＋存到檔案」送 Hello（需確認）→ 分頁 2 收到 → 停止 → 伺服器上沒有殘留的 sleep | 14/14 |
| 7 | 加入規則：終端機裝置只能單獨使用、dd 是寫入拼塊、od 可接過濾；dd 寫入裝置時不執行也不要求確認 | 8/8 |

### 3. 回歸測試

- 階段 05 `vt-file-blocks`：167/167。分類檢查改成「階段 05 的 26 種性質不變」。
- 階段 04 `vt-exercise-blocks`：116/116；階段 02 `vt-blocks-probe`：70/70；階段 03 `vt-local-probe`：19/19；`vt-model-probe` 全過。
- 核心 `vt-exercises 8／9／10／11`：18/18、15/15、12/12、14/14；單元測試 29/29。

### 4. Claude 的錯誤

| 問題 | 發現方式 | 處理 |
|---|---|---|
| 第 14 題核心寫成 `man 4 random`，但「說明文件」拼塊從階段 04 起固定是 `MANPAGER=cat MANWIDTH=80 man … \| col -bx` | `vt-device-blocks` 逐字比對 | 改核心的題目（和第 8 章一致），不是 inkling 的錯 |
| 06d 規格指定區塊大小只用 Stepper（一次加減 1），課本的 `bs=100` 要從 512 按 412 次 | 寫 UI 測試時發現 | 回饋 06e，說明是規格錯誤；一次修好 |

### 5. 實機操作（UI 自動化 `Chapter11Tour`）

截圖 34～41：dd 參數與確認 → od 顯示全部是 0 → `ls -l /dev/sd* /dev/hd*`（b 裝置）→ ⌘T 開分頁 2 執行終端機裝置 → 分頁 1 送 Hello → 分頁 2 收到 → 清理 `rm -r ~/test`。

- 第一次執行：測試腳本的問題（不是 App 的錯）。拼塊面板捲到下方後，「複製位元組」在可見範圍上面，點擊落在分頁列 → 面板的按鈕也改成先捲到可見再點（和參數欄位相同的方式）。
- 第二次執行通過，8 張截圖都正確：區塊大小可以直接輸入 100、預覽 `dd if=/dev/zero of=zeroes.txt count=1 bs=100`；od 顯示 `*` 與 `0000140 000000 000000`；`/dev/sda` 是 `b`、`/dev/hd*` 不存在（結束碼 2）；分頁 2 顯示 `/dev/pts/0` 與 `tester pts/0 … (172.17.0.1)`、綠點執行中；分頁 1 送出後分頁 2 出現 Hello。跑完後伺服器上沒有 `~/test`，也沒有殘留的 sleep。
- 這次的畫面沒有發現 App 的問題。

## 結論

- 5 個步驟**全部第 0 輪編譯成功**，驗收 89/89，第 11 章 14 題都能用拼塊完成，包括需要終端機裝置的第 13 題。
- 把大檔案拆小、每步只改 1～3 個小檔案，是這次全部一次成功的主因；05a 的失敗沒有再發生。
- 這一章的兩個錯誤都在 Claude 這邊（題目指令和既有拼塊不一致、參數畫面規格不好用），都由驗收工具或寫 UI 測試時抓到。
