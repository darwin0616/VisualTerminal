# 階段 13：錯誤訊息與保護檔案（以 linuxfun 第 18 章練習為驗收標準）

- 日期：2026-12-17
- 模型：inkling-2-mini（Ollama，think=minimal，seed 42，num_ctx 32768）
- 需求原文：[`13a`](../steps/13a-redirect-kinds.md)、[`13b`](../steps/13b-redirect-commands.md)、[`13c`](../steps/13c-redirect-rules.md)、[`13d`](../steps/13d-redirect-model.md)、[`13e`](../steps/13e-redirect-editors.md)
- 完整請求與回覆：[`runs/13-redirect-blocks/`](runs/13-redirect-blocks/)
- 題目與逐題結果：[`exercises/chapter18.md`](../exercises/chapter18.md)

## 背景與分工

第 18 章（I/O redirection）6 題。設計由 Claude 決定，沒有另外詢問使用者。練習題只用到 noclobber、附加與 here document，所以「錯誤訊息」的驗收改用課本 18.3～18.7 的例子。

| 誰 | 做什麼 |
|---|---|
| **Claude** | 核心：noclobber 的狀態、`$-`；第 18 章 6 題；驗收工具 `vt-redirect-blocks`、UI 測試 `Chapter18Tour` |
| **inkling** | 2 種新拼塊、組裝規則、工作區、參數畫面 |

13c、13d 的規格附了不少程式碼片段，所以結果不能和「只給文字規格」的步驟直接比較。

## 開發過程（真實紀錄）

| 步驟 | 檔案 | 要求 | 輪次 | 耗時 | 產生 token | 讀入 token | 結果 |
|---|---|---|---|---|---|---|---|
| 13a | BlockKind、BlockOptions | 2 種拼塊的宣告 | 0 | 509.3 秒 | 6153 | 7405 | **編譯成功** |
| 13b | Block、BlockCommand | 欄位與指令 | 0 | 575.4 秒 | 7750 | 8692 | **編譯成功** |
| 13c | Pipeline | 「錯誤訊息」的組裝 | 0 | 408.2 秒 | 5396 | 5347 | **編譯成功** |
| 13d | WorkspaceModel | noclobber、加入規則 | 0 | 490.0 秒 | 6661 | 7998 | **編譯成功** |
| 13e | BlockControls | 參數畫面 | 0 | 748.8 秒 | 8693 | 9778 | **編譯成功** |

5 個步驟都在第 0 輪編譯成功，共約 46 分鐘。

## 測試了什麼

### 1. 程式碼審查（Claude 逐檔閱讀 diff）：inkling 0 個邏輯錯誤

- 刪掉 `BlockKind.swift`、`BlockOptions.swift` 重複的 `// File:` 標頭。
- 規格（Claude 寫的）有一處說法不準：「錯誤訊息也存進去」在管線裡只包含最後一個指令的錯誤，改成「最後一個指令的錯誤訊息也存進去」。

### 2. 拼塊驗收 `vt-redirect-blocks`（95 項，第一次就全過）

| 區塊 | 內容 |
|---|---|
| 1、2 | 用拼塊重組 6 題逐字相同；在測試伺服器上做完 6 題 |
| 3 | 課本 18.2～18.7 的例子、12 種不能執行的組合、分類 |
| 4 | **用 App 的 WorkspaceTabs 做完 6 題**（第 5 題用兩個分頁） |
| 5 | 實際導向的結果：分開存、一起存、併入後過濾看得到、`2>&1 >` 的順序、保護與強制覆蓋、分頁各自設定 |
| 6 | 加入的規則 |

### 3. 回歸測試

- `vt-wildcard-blocks` 116、`vt-history-blocks` 74（種類總數改成只看階段 11 的 45 種）、`vt-embed-blocks` 92、`vt-variable-blocks` 109、`vt-line-blocks` 129、`vt-shell-blocks` 147、`vt-device-blocks` 89、`vt-file-blocks` 167（ReadMode 改成至少 7 種）、`vt-exercise-blocks` 116、`vt-blocks-probe` 88、`vt-local-probe` 19、`vt-model-probe`，全過。
- 核心 `vt-exercises 8～18`：18、15、12、14、19、10、11、8、9、17、6 全過；單元測試 59/59；App `xcodebuild` 成功。

### 4. 實機操作（UI 自動化 `Chapter18Tour`）

2026-12-17 執行一次就通過（217 秒），截圖 87～91：第二次存檔顯示 cannot overwrite existing file、關閉 noclobber 後的 `$-`、「錯誤訊息」拼塊、`ls /nosuch 2>&1 | wc -l` 得到 1、here document 建立的人名清單。測試後伺服器上沒有殘留。

逐張看過，功能都正確。兩點說明：

- 截圖 88 只拍到關閉後的 `hBc`；開啟時有 `C` 的那一筆在捲動範圍外（由 `vt-exercises 18` 與 `vt-redirect-blocks` 第 3 題檢查）。
- 「錯誤訊息」和前一塊之間仍有向下箭頭，和管線的畫法相同；實際上它不是管線的下一步。之後可以考慮拿掉。

## 結論

- 5 個步驟全部第 0 輪編譯成功，審查、驗收、回歸都沒有發現 inkling 的邏輯錯誤。
- 這次改寫了共用的組裝函式（`segmentParts`），舊的驗收全部重跑都沒有退步。
