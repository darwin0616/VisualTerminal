# 階段 14：過濾拼塊（以 linuxfun 第 19 章練習為驗收標準）

- 日期：2026-12-17
- 模型：inkling-2-mini（Ollama，think=minimal，seed 42，num_ctx 32768）
- 需求原文：[`14a`](../steps/14a-filter-kinds.md)、[`14b`](../steps/14b-filter-commands.md)、[`14c`](../steps/14c-filter-write.md)、[`14d`](../steps/14d-filter-editors.md)
- 完整請求與回覆：[`runs/14-filter-blocks/`](runs/14-filter-blocks/)
- 題目與逐題結果：[`exercises/chapter19.md`](../exercises/chapter19.md)

## 背景與分工

第 19 章（filters）8 題。設計由 Claude 決定，沒有另外詢問使用者。順便拿掉階段 13 留下的「錯誤訊息」前面的箭頭。

| 誰 | 做什麼 |
|---|---|
| **Claude** | 核心：欄位清單的檢查；第 19 章 8 題；驗收工具 `vt-filter-blocks`、UI 測試 `Chapter19Tour` |
| **inkling** | 6 種新拼塊、5 種現有拼塊的新選項、tee 的確認、參數畫面 |

14b、14d 這次大多是文字規格（指令與畫面的描述），只附少量程式碼片段；14c 幾乎逐行指定。

## 開發過程（真實紀錄）

| 步驟 | 檔案 | 要求 | 輪次 | 耗時 | 產生 token | 讀入 token | 結果 |
|---|---|---|---|---|---|---|---|
| 14a | BlockKind、BlockOptions | 6 種拼塊與 6 組選項的宣告 | 0 | 590.1 秒 | 7562 | 8145 | **編譯成功** |
| 14b | Block、BlockCommand | 欄位與指令 | 0 | 759.6 秒 | 10181 | 9574 | **編譯成功** |
| 14c | Pipeline、PipelineEditorView、BlockPaletteView、BlockCard | tee 的確認與標籤、拿掉箭頭 | 0 | 534.5 秒 | 7443 | 8578 | **編譯成功** |
| 14d | BlockControls | 參數畫面 | 0 | 988.4 秒 | 11456 | 11159 | **編譯成功** |

4 個步驟都在第 0 輪編譯成功，共約 48 分鐘。

## 測試了什麼

### 1. 程式碼審查（Claude 逐檔閱讀 diff）：0 個錯誤

沒有需要修改的地方，這次也沒有重複的檔案標頭。

### 2. 拼塊驗收 `vt-filter-blocks`（93 項全過）

| 區塊 | 內容 |
|---|---|
| 1、2 | 用拼塊重組 8 題逐字相同；在測試伺服器上做完 8 題 |
| 3 | 課本 19.3～19.11 的例子，**在伺服器上執行並比對輸出** |
| 4 | 11 種不完整或惡意的設定、加引號、分類、圖示 |
| 5 | **用 App 的 WorkspaceTabs 做完 8 題**（第 2 題用兩個分頁） |
| 6 | tee 執行前先確認、取消後檔案不變、加入與移動的規則 |

### 3. 回歸測試

- 第一次執行時，驗收工具本身有型別錯誤（Claude 寫的），整個 `swift build` 失敗，當時的回歸可能用到舊的執行檔，**不列入結果**；修正後全部重跑。
- `vt-redirect-blocks` 95、`vt-wildcard-blocks` 116、`vt-history-blocks` 74、`vt-embed-blocks` 92、`vt-variable-blocks` 109、`vt-line-blocks` 129、`vt-shell-blocks` 147、`vt-device-blocks` 89、`vt-file-blocks` 167、`vt-exercise-blocks` 116、`vt-blocks-probe` 94、`vt-local-probe` 19、`vt-model-probe`，全過。
- 核心 `vt-exercises 8～19`：18、15、12、14、19、10、11、8、9、17、6、8 全過；單元測試 61/61；App `xcodebuild` 成功。

### 4. 實機操作（UI 自動化 `Chapter19Tour`）

2026-12-17 經使用者同意後執行，第一次就通過（127 秒），截圖 92～97 逐張檢查，畫面正常。

| 截圖 | 內容 |
|---|---|
| 92 | 第 1 題：`cut -d: -f1` 取出 root、tester |
| 93 | 轉換字元選「合併重複（-s）」的參數畫面 |
| 94 | 第 5 題：IP 位址與子網路遮罩（先搜尋再取前 10 行，所以 127.0.0.1 也列出來） |
| 95 | tee 執行前先確認，拼塊清單上有「寫入」標籤 |
| 96 | 第 7 題的做法加上 tee 與排序：每個單字一行 |
| 97 | 比較清單的參數畫面（只看畫面，沒有執行） |

畫面上沒有操作的：第 2、3、4、6 題、現有拼塊的新選項，以及「錯誤訊息」前面已拿掉的箭頭。前兩項由 `vt-filter-blocks` 驗收；箭頭只有程式碼審查，沒有截圖。

## 結論

- 4 個步驟全部第 0 輪編譯成功，審查、驗收、回歸都沒有發現 inkling 的錯誤。
- 新增「各自獨立的拼塊」是 inkling 最穩定的工作；過去的錯誤都出在改寫共用的規則（階段 10）。
