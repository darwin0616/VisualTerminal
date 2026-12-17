# 階段 10：內嵌 $( ) 與 set -u（以 linuxfun 第 15 章練習為驗收標準）

- 日期：2026-12-17
- 模型：inkling-2-mini（Ollama，think=minimal，seed 42，num_ctx 32768）
- 需求原文：[`10a`](../steps/10a-embed-kinds.md)、[`10b`](../steps/10b-embed-commands.md)、[`10c`](../steps/10c-embed-rules.md)、[`10d`](../steps/10d-embed-model.md)、[`10e`](../steps/10e-embed-editors.md)
- 完整請求與回覆：[`runs/10-embed-blocks/`](runs/10-embed-blocks/)
- 題目與逐題結果：[`exercises/chapter15.md`](../exercises/chapter15.md)

## 背景與分工

第 15 章（shell embedding and options）8 題。設計由 Claude 決定，沒有另外詢問使用者：內嵌做成連接拼塊（左邊整段的結果當成右邊的參數），`set -u` 和 `set -x` 一樣由 App 記住。

| 誰 | 做什麼 |
|---|---|
| **Claude** | 核心：`set -u` 的狀態；第 15 章 8 題；驗收工具 `vt-embed-blocks`、UI 測試 `Chapter15Tour` |
| **inkling** | 2 種新拼塊、接收內嵌的參數、組裝規則、工作區、參數畫面 |

核心先用 `vt-exercises 15` 驗證 8/8（第一次就全過），再把工作交給 inkling。

## 開發過程（真實紀錄）

| 步驟 | 檔案 | 要求 | 輪次 | 耗時 | 產生 token | 讀入 token | 結果 |
|---|---|---|---|---|---|---|---|
| 10a | BlockKind、BlockOptions | 2 種拼塊的宣告 | 0 | 451.8 秒 | 5530 | 6557 | **編譯成功** |
| 10b | Block、BlockCommand | 接收內嵌的參數、set -u | 0 | 434.4 秒 | 6172 | 7620 | **編譯成功** |
| 10c | Pipeline | 內嵌的組裝（多層、包住左邊整段） | 0 | 318.0 秒 | 4460 | 4661 | **編譯成功** |
| 10d | WorkspaceModel | set -u、加入規則 | 0 | 395.7 秒 | 5764 | 6767 | **編譯成功** |
| 10e | BlockControls | 參數畫面 | 0 | 578.0 秒 | 7003 | 8185 | **編譯成功** |

5 個步驟都在第 0 輪編譯成功，共約 36 分鐘。

## 測試了什麼

### 1. 程式碼審查（Claude 逐檔閱讀 diff）：2 個錯誤

都是「編譯成功，但弄壞既有功能」，由 Claude 直接修正（程式裡標記【Claude 修正】）：

| 步驟 | 錯誤 | 影響 |
|---|---|---|
| 10c | 把組裝改成一段一段處理時，漏掉規格寫的「一段的情況不變」 | 單獨的「終端機裝置」不能執行；`cd /etc &` 變成可以執行 |
| 10d | 「有子 shell 就不能加」沒有限定是「內嵌」 | `;`、`&&`、`\|\|` 不能接在「子 shell」後面 |

修正前先跑一次回歸：第 11、13、14 章的驗收工具（`vt-device-blocks`、`vt-line-blocks`、`vt-variable-blocks`）都抓得到，**新寫的 `vt-embed-blocks` 反而全過**。改到共用的規則時，舊的驗收工具一定要重跑。

### 2. 拼塊驗收 `vt-embed-blocks`（92 項全過）

| 區塊 | 內容 |
|---|---|
| 1、2 | 用拼塊重組 8 題逐字相同；在測試伺服器上做完 8 題 |
| 3、4 | 多層內嵌、包住左邊整段、過濾與存檔、多行文字、不能接收的拼塊、內嵌裡的寫入與刪除、分類 |
| 5 | **用 App 的 WorkspaceTabs 做完 8 題** |
| 6 | `set -u` 時遇到錯誤就停止、位置與變數照常更新、內嵌不影響外面、內嵌裡有寫入時先確認、分頁各自設定 |
| 7 | 加入的規則 |

### 3. 回歸測試（修正後）

- `vt-variable-blocks` 109（種類總數改成只看階段 09 的 41 種）、`vt-line-blocks` 129、`vt-shell-blocks` 147（補上新的操作種類才能編譯）、`vt-device-blocks` 89、`vt-file-blocks` 167、`vt-exercise-blocks` 116、`vt-blocks-probe` 84、`vt-local-probe` 19、`vt-model-probe` 12，全過。
- 核心 `vt-exercises 8～15`：18、15、12、14、19、10、11、8 全過；單元測試 50/50；App `xcodebuild` 成功。
- 修正前的 `vt-device-blocks` 中途中斷，在測試伺服器留下 `~/test`，影響到第 8、11 章的結果；清掉後重跑都通過。

### 4. 實機操作（UI 自動化 `Chapter15Tour`）

2026-12-17 執行一次就通過（258 秒），截圖 69～74：`ls -l $(which passwd)`、`echo $(cd /var ; ls)` 之後位置不變、內嵌裡的變數外面看不到、`set -u` 的 unbound variable、`set +u`、`set -x` 顯示 `++`（子 shell）。測試後伺服器上沒有殘留。

逐張看過，沒有需要修改的問題。「內嵌 $( )」的卡片本身在捲動範圍外，截圖只拍到它組出的指令。

## 結論

- 5 個步驟**全部第 0 輪編譯成功**，但有 2 個邏輯錯誤。
- 兩個都出在「改寫共用的規則」，不是新功能本身。
