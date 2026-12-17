# 階段 12：萬用字元與刪除前列出檔案（以 linuxfun 第 17 章練習為驗收標準）

- 日期：2026-12-17
- 模型：inkling-2-mini（Ollama，think=minimal，seed 42，num_ctx 32768）
- 需求原文：[`12a`](../steps/12a-wildcard-commands.md)、[`12b`](../steps/12b-wildcard-confirm.md)、[`12c`](../steps/12c-wildcard-editors.md)、[`12d`](../steps/12d-wildcard-views.md)
- 完整請求與回覆：[`runs/12-wildcard-blocks/`](runs/12-wildcard-blocks/)
- 題目與逐題結果：[`exercises/chapter17.md`](../exercises/chapter17.md)

## 背景與分工

第 17 章（file globbing）17 題。設計由 Claude 決定，沒有另外詢問使用者。

| 誰 | 做什麼 |
|---|---|
| **Claude** | 核心：`[ ]` 萬用字元、`globWords`、`ShellSession.matches`；第 17 章 17 題；驗收工具 `vt-wildcard-blocks`、UI 測試 `Chapter17Tour` |
| **inkling** | 展開的選項與開關、確認之前列出檔案、確認畫面、放回拼塊的文字 |

12b、12c、12d 的規格附了不少程式碼片段，所以結果不能和「只給文字規格」的步驟直接比較。

## 開發過程（真實紀錄）

| 步驟 | 檔案 | 要求 | 輪次 | 耗時 | 產生 token | 讀入 token | 結果 |
|---|---|---|---|---|---|---|---|
| 12a | Block、BlockCommand | 展開的選項與指令 | 0 | 512.8 秒 | 7178 | 8247 | **編譯成功** |
| 12b | Pipeline、WorkspaceModel | 確認之前列出符合的檔案 | 0 | 788.6 秒 | 9716 | 11047 | **編譯成功** |
| 12c | BlockCard、BlockControls | 兩個開關 | 0 | 840.9 秒 | 9703 | 10948 | **編譯成功** |
| 12d | WorkspaceView、OutputLogView | 確認畫面、放回拼塊的文字 | 0 | 249.0 秒 | 3724 | 5002 | **編譯成功** |

4 個步驟都在第 0 輪編譯成功，共約 40 分鐘。

## 測試了什麼

### 1. 程式碼審查（Claude 逐檔閱讀 diff）：0 個邏輯錯誤

只刪掉 `Pipeline.swift`、`WorkspaceModel.swift` 重複的 `// File:` 標頭（規格寫了不要重複，仍然發生）。

### 2. 拼塊驗收 `vt-wildcard-blocks`（116 項，第一次就全過）

| 區塊 | 內容 |
|---|---|
| 1、2 | 用拼塊重組 17 題逐字相同；在測試伺服器上做完 17 題 |
| 3 | 8 種拼塊展開與不展開的寫法、不完整的 `[`、展開檔名 |
| 4 | 確認畫面的文字：沒有符合、剛好 10 個、超過 10 個、`-` 開頭、換行 |
| 5 | **用 App 的 WorkspaceTabs 做完 17 題** |
| 6 | 刪除、搬移、複製、改名前列出的檔案；**實際刪除的和列出的相同**；取消；一行多個指令；查詢時改了拼塊；重複執行 |

### 3. 回歸測試

- `vt-history-blocks` 74、`vt-embed-blocks` 92、`vt-variable-blocks` 109、`vt-line-blocks` 129、`vt-shell-blocks` 147、`vt-device-blocks` 89、`vt-file-blocks` 167（改成等查詢結束再確認）、`vt-exercise-blocks` 116、`vt-blocks-probe` 86、`vt-local-probe` 19、`vt-model-probe`，全過。
- 核心 `vt-exercises 8～17`：18、15、12、14、19、10、11、8、9、17 全過；單元測試 57/57（第 9 章「`[ab]` 要加引號」的測試依新行為修改）；App `xcodebuild` 成功。

### 4. 實機操作（UI 自動化 `Chapter17Tour`）

2026-12-17 執行一次就通過（174 秒），截圖 81～86：`ls file*[0-9]`、關閉展開後找不到、`echo *`、刪除 `File*` 之前列出 File2 與 File3、刪除後只少了這兩個、放回拼塊的按鈕有文字。測試後伺服器上沒有殘留。逐張看過，沒有需要修改的問題。

## 結論

- 4 個步驟全部第 0 輪編譯成功，審查、驗收、回歸都沒有發現邏輯錯誤。
- 刪除之前看得到實際會刪掉哪些檔案，是這一階段對新手最有用的改變。
