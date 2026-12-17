# 階段 09：變數、子 shell 與提示字元（以 linuxfun 第 14 章練習為驗收標準）

- 日期：2026-12-17
- 模型：inkling-2-mini（Ollama，think=minimal，seed 42，num_ctx 32768）
- 需求原文：[`09a`](../steps/09a-variable-kinds.md)、[`09b`](../steps/09b-variable-commands.md)、[`09c`](../steps/09c-variable-rules.md)、[`09d`](../steps/09d-variable-model.md)、[`09e`](../steps/09e-variable-editors.md)、[`09f`](../steps/09f-log-prompt.md)
- 完整請求與回覆：[`runs/09-variable-blocks/`](runs/09-variable-blocks/)
- 題目與逐題結果：[`exercises/chapter14.md`](../exercises/chapter14.md)

## 背景與分工

第 14 章（shell variables）11 題：設定、匯出、移除變數，代入 `$NAME`，子 shell，`PS1`。延續第 12 章的決定（狀態由 App 記住、執行中可以輸入），這次由 Claude 決定設計，沒有另外詢問使用者：變數由 App 記住、子 shell 真的執行 `bash`、設定 PS1 後紀錄的提示字元跟著改。

| 誰 | 做什麼 |
|---|---|
| **Claude** | 核心：變數的回報與記住、`ShellQuote.expanding`、提示字元，6 個單元測試；第 14 章 11 題；驗收工具 `vt-variable-blocks`、UI 測試 `Chapter14Tour` |
| **inkling** | 3 種新拼塊、指令、管線規則、工作區、參數畫面、提示字元的顯示 |

核心先用 `vt-exercises 14` 驗證 11/11（第一次就全過），再把工作交給 inkling。

## 開發過程（真實紀錄）

| 步驟 | 檔案 | 要求 | 輪次 | 耗時 | 產生 token | 讀入 token | 結果 |
|---|---|---|---|---|---|---|---|
| 09a | BlockKind、BlockOptions | 3 種拼塊與 2 組選項的宣告 | 0 | 419.1 秒 | 5130 | 6200 | **編譯成功** |
| 09b | Block、BlockCommand | 欄位與指令、「輸入文字」代入變數 | 0 | 401.1 秒 | 5890 | 7314 | **編譯成功** |
| 09c | Pipeline | 背景執行的限制、鍵盤輸入、變數名稱 | 0 | 177.8 秒 | 2743 | 3842 | **編譯成功** |
| 09d | WorkspaceModel | 記住變數、提示字元、加入規則 | 0 | 423.3 秒 | 5842 | 6783 | **編譯成功** |
| 09e | BlockControls | 參數畫面 | 0 | 544.1 秒 | 6751 | 7896 | **編譯成功** |
| 09f | OutputLogView | 自訂的提示字元 | 0 | 118.2 秒 | 1783 | 2824 | **編譯成功** |

6 個步驟都在第 0 輪編譯成功，共約 35 分鐘。這次 6 步一次排好、自動接續執行。

## 測試了什麼

### 1. 程式碼審查（Claude 逐檔閱讀 diff）

6 步都完全照規格，只刪掉 6 個檔案開頭重複的 `// File:`。

### 2. 拼塊驗收 `vt-variable-blocks`（109 項全過）

| 區塊 | 內容 |
|---|---|
| 1、2 | 用拼塊重組 11 題逐字相同；在測試伺服器上做完 11 題 |
| 3、4 | 惡意的值與名稱、代入變數時不會執行 `$( )`、多行文字、背景執行的限制、分類 |
| 5 | **用 App 的 WorkspaceTabs 做完 11 題**（第 8 題在輸入欄打指令） |
| 6 | 提示字元：用執行前的位置、`set -x` 不會混進來、顏色、移除後恢復 |
| 7 | 同一行接續使用變數、失敗與中途停止時不變、唯讀變數、子 shell 不影響外面、分頁各自獨立、移除 HOME |
| 8 | 加入的規則 |

第一次執行時驗收工具自己中斷（Claude 漏了處理 `set -x` 這個操作），修正後 109 項全過；App 的程式沒有改。

### 3. 回歸測試

- `vt-line-blocks` 129（種類總數改成只看階段 08 的 38 種）、`vt-shell-blocks` 147、`vt-device-blocks` 89、`vt-file-blocks` 167、`vt-exercise-blocks` 116、`vt-blocks-probe` 82、`vt-local-probe` 19、`vt-model-probe` 12，全過。
- 核心 `vt-exercises 8～14`：18、15、12、14、19、10、11 全過；單元測試 49/49；App `xcodebuild` 成功。

### 4. 實機操作（UI 自動化 `Chapter14Tour`）

2026-12-17 執行一次就通過（205 秒），截圖 60～68：代入 `$USER`、設定變數、`set | grep`、`env`、一行設定兩個變數、子 shell 只看得到匯出的變數、Dumbledore、設定 PS1、之後的提示字元（`02:02:47 tester@cd7dd7729114 etc$ pwd`）。測試後伺服器上沒有殘留。

逐張看過，沒有需要修改的問題。「變數」拼塊最下面的「目前的變數」清單在捲動範圍外，截圖沒有拍到。

## 結論

- 6 個步驟**全部第 0 輪編譯成功**，審查沒有需要修改的地方，第 14 章 11 題都能用拼塊完成。
