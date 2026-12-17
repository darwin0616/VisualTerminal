# 階段 11：歷史紀錄與重複執行（以 linuxfun 第 16 章練習為驗收標準）

- 日期：2026-12-17
- 模型：inkling-2-mini（Ollama，think=minimal，seed 42，num_ctx 32768）
- 需求原文：[`11a`](../steps/11a-history-kinds.md)、[`11b`](../steps/11b-history-actions.md)、[`11c`](../steps/11c-history-model.md)、[`11d`](../steps/11d-history-views.md)
- 完整請求與回覆：[`runs/11-history-blocks/`](runs/11-history-blocks/)
- 題目與逐題結果：[`exercises/chapter16.md`](../exercises/chapter16.md)

## 背景與分工

第 16 章（shell history）9 題。設計由 Claude 決定，沒有另外詢問使用者：歷史由 App 記住，重複執行是把當時的拼塊放回來再執行。

| 誰 | 做什麼 |
|---|---|
| **Claude** | 核心 `CommandHistory`、HISTSIZE 等變數；第 16 章 9 題；驗收工具 `vt-history-blocks`、UI 測試 `Chapter16Tour` |
| **inkling** | 2 種新拼塊、工作區的歷史與重複執行、參數畫面、放回拼塊按鈕 |

11c、11d 的規格附了不少程式碼片段（方法幾乎是逐行給的），所以這次的結果不能和「只給文字規格」的步驟直接比較。

## 開發過程（真實紀錄）

| 步驟 | 檔案 | 要求 | 輪次 | 耗時 | 產生 token | 讀入 token | 結果 |
|---|---|---|---|---|---|---|---|
| 11a | BlockKind、BlockOptions | 2 種拼塊的宣告、isAlone | 0 | 486.4 秒 | 5798 | 6992 | **編譯成功** |
| 11b | Block、BlockCommand | 欄位與操作、copied() | 0 | 470.5 秒 | 6542 | 7844 | **編譯成功** |
| 11c | WorkspaceModel | 記住指令、重複執行、放回拼塊、加入規則 | 0 | 457.0 秒 | 6126 | 7878 | **編譯成功** |
| 11d | BlockControls、OutputLogView | 參數畫面、放回拼塊按鈕 | 0 | 775.3 秒 | 9376 | 10558 | **編譯成功** |

4 個步驟都在第 0 輪編譯成功，共約 36 分鐘。

## 測試了什麼

### 1. 程式碼審查（Claude 逐檔閱讀 diff）：0 個錯誤

都符合規格，沒有需要修正的地方。階段 10 出錯的「加入拼塊的規則」，這次改成共用的 `isAlone`，4 個條件各少了 3～4 項，也沒有漏改。

### 2. 拼塊驗收 `vt-history-blocks`（74 項，第一次就全過）

| 區塊 | 內容 |
|---|---|
| 1、2 | 用拼塊重組 9 題逐字相同；在測試伺服器上做完 9 題 |
| 3 | 操作、預設值、不完整的設定、分類、不能和其他拼塊組在一起 |
| 4 | **用 App 的 WorkspaceTabs 做完 9 題** |
| 5 | 重複整行指令、切換目錄、變數、背景執行、`rm -i` 的回答；**重複寫入與刪除一樣先確認**；找不到的指令 |
| 6 | 放回拼塊不影響紀錄、HISTSIZE 改變保留數量、分頁各自一份、伺服器沒有 `~/.bash_history` |
| 7 | 加入的規則 |

### 3. 回歸測試

- `vt-embed-blocks` 92（種類總數改成只看階段 10 的 43 種）、`vt-variable-blocks` 109、`vt-line-blocks` 129、`vt-shell-blocks` 147（之後新增的操作改用 `default`）、`vt-device-blocks` 89、`vt-file-blocks` 167、`vt-exercise-blocks` 116、`vt-blocks-probe` 86、`vt-local-probe` 19、`vt-model-probe`，全過。
- 核心 `vt-exercises 8～16`：18、15、12、14、19、10、11、8、9 全過；單元測試 54/54；App `xcodebuild` 成功。

### 4. 實機操作（UI 自動化 `Chapter16Tour`）

2026-12-17 執行一次就通過（130 秒），截圖 75～80：`!!` 的「會執行：…」預覽、`!!` 與 `!e` 執行後拼塊換成當時的、`history` 的編號、`!1`、`HISTSIZE` 1000 → 5000、從輸出紀錄放回拼塊。測試後伺服器上沒有殘留。

逐張看過，功能都正確。兩點說明：

- 畫面上第 3 題用預設的 `history 10`（課本是 `history 5`；逐字相同的版本由 `vt-history-blocks` 檢查）。
- 「放回拼塊」的按鈕只有小圖示，沒有文字，滑鼠停在上面才有說明，新手可能不會注意到。

## 結論

- 4 個步驟全部第 0 輪編譯成功，審查、驗收、回歸都沒有發現錯誤。
- 規格給得越具體（包含方法的程式碼），錯誤越少，但 Claude 寫規格的工作也越多。
