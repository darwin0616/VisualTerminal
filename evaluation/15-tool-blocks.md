# 階段 15：尋找、壓縮、日期拼塊（以 linuxfun 第 20 章練習為驗收標準）

- 日期：2026-12-17
- 模型：inkling-2-mini（Ollama，think=minimal，seed 42，num_ctx 32768）
- 需求原文：[`15a`](../steps/15a-tool-kinds.md)、[`15b`](../steps/15b-tool-commands.md)、[`15c`](../steps/15c-tool-confirm.md)、[`15d`](../steps/15d-tool-editors.md)
- 完整請求與回覆：[`runs/15-tool-blocks/`](runs/15-tool-blocks/)
- 題目與逐題結果：[`exercises/chapter20.md`](../exercises/chapter20.md)

## 開發過程（真實紀錄）

Claude 寫核心（`ShellQuote.placeholder`、`ShellSession.found`）、10 題、驗收工具與 UI 測試；inkling 寫拼塊、確認流程與畫面。

| 步驟 | 檔案 | 要求 | 輪次 | 耗時 | 產生 token | 讀入 token | 結果 |
|---|---|---|---|---|---|---|---|
| 15a | BlockKind、BlockOptions | 7 種拼塊與選項的宣告 | 0 | 774.0 秒 | 8909 | 9278 | **編譯成功** |
| 15b | Block、BlockCommand | 欄位與指令 | 0 | 1137.6 秒 | 13330 | 11730 | **編譯成功** |
| 15c | Pipeline、WorkspaceModel、BlockCard | find 動作的確認 | 0 | 1140.5 秒 | 12813 | 14214 | **編譯成功** |
| 15d | BlockControls | 參數畫面 | 0 | 1400.9 秒 | 14748 | 13387 | **編譯成功** |

4 個步驟都在第 0 輪編譯成功，共約 74 分鐘。

## 審查與驗收找到的問題

| 步驟 | 問題 | 影響 | 處理 |
|---|---|---|---|
| 15b | `findListCommand` 漏了規格寫的「`command` 是 nil 時回傳 nil」 | 沒有實際影響：沒填完時不能執行 | Claude 修正；`vt-tool-blocks` 抓到 |
| 15c | 3 個檔案重複 `// File:` 標頭 | 無 | Claude 刪除 |
| 15d | 「年」欄位漏了 `.roundedBorder` | 只影響外觀 | Claude 補上 |

## 測試了什麼

- `vt-tool-blocks`（**103 項**，修正後全過）：重組 10 題逐字相同、在伺服器上做完 10 題、每種選項的指令、gzip／bzip2 壓縮還原、不完整的設定；用 WorkspaceTabs 做完 10 題；find 刪除前列出的檔案、取消、逐一詢問回答 y 與 n、目的地目錄不存在時檔案都還在。
- 回歸：其他 11 個 `-blocks` 驗收、`vt-blocks-probe` 101、`vt-local-probe` 19、`vt-model-probe`、`vt-exercises 8～20`、單元測試 63/63、App `xcodebuild`，全過。
- 回歸第一次有 3 項沒過，都是檢查本身過時：`vt-redirect-blocks` 寫死最後一個讀取方式、`vt-wildcard-blocks` 寫死 8 種（現在 11 種）、`vt-local-probe` 因為重建測試伺服器時保留的舊容器而多列一個。更新檢查並刪除舊容器後重跑通過。

### 實機操作（UI 自動化 `Chapter20Tour`）

2026-12-17 經使用者同意後執行，第一次就通過（164 秒），截圖 98～103 逐張檢查，畫面正常。

| 截圖 | 內容 |
|---|---|
| 98 | 尋找檔案：起點與名稱條件 |
| 99 | 第 8 題：對每個檔案「移動或改名」，目的地 `{}l` |
| 100 | 執行前先列出找到的 2 個檔案，再確認 |
| 101 | 改名與 gzip 之後：`one.html.gz`、`two.html` |
| 102 | 第 7 題：建立自己的索引，再用 locate 找到檔案 |
| 103 | 第 10 題：1752 年 9 月，2 日的隔天是 14 日 |

畫面上沒有操作的：find 的時間條件、刪除與逐一詢問，解壓縮，bzip2，日期的其他格式。這些由 `vt-tool-blocks` 驗收。

## 結論

- 這次 15c 改的是共用的確認流程，規格逐行指定，舊驗收沒有發現功能被改壞。
- inkling 漏掉一個規格裡的條件，編譯不會發現，靠驗收才抓到。
