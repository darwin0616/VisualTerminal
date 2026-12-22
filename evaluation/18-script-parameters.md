# 階段 18：script 的參數與執行中輸入（以 linuxfun 第 25 章練習為驗收標準）

- 日期：2026-12-22
- 模型：inkling-2-mini（Ollama，think=minimal，seed 42，num_ctx 32768）
- 需求原文：[`18a`](../steps/18a-script-arguments.md)、[`18b`](../steps/18b-script-input.md)、[`18c`](../steps/18c-script-arguments-editor.md)
- 完整請求與回覆：[`runs/18-script-parameters/`](runs/18-script-parameters/)（`failed-oom/` 是失敗的那次請求）
- 題目與逐題結果：[`exercises/chapter25.md`](../exercises/chapter25.md)

## 開發過程（真實紀錄）

Claude 寫 4 題（第 3、4 題課本沒有解答）、驗收工具與 UI 測試；inkling 替「執行 script」加上參數（沿用 `paths` 清單）與執行中輸入回答。沒有新拼塊，仍是 63 種。

| 步驟 | 檔案 | 要求 | 輪次 | 耗時 | 產生 token | 讀入 token | 結果 |
|---|---|---|---|---|---|---|---|
| 18a | Block、BlockCommand | 參數接在指令最後，參數可以用萬用字元 | 0 | 944.2 秒 | 11910 | 13536 | **編譯成功** |
| 18b | Pipeline | 執行 script 時可以輸入回答 | 0 | 318.3 秒 | 4657 | 5762 | **編譯成功** |
| 18c | BlockControls | 參數清單與說明 | 0 | 1373.8 秒 | 14434 | 15642 | **編譯成功** |

3 個步驟都在第 0 輪編譯成功，共約 44 分鐘。

### GPU 記憶體不足（3 次失敗）

原本 18a 一次修改 Block、BlockCommand、Pipeline 3 個檔案。3 次都在模型讀入 prompt 時失敗（Ollama 回 HTTP 500，`[METAL] Insufficient Memory`），原始碼自動還原：

1. 第 1、2 次：Docker 約 6 GB、Safari 約 3.5 GB，加上 inkling 22 GB，這台 Mac 共 32 GB。
2. 第 3 次：使用者重開機，只開測試伺服器，仍然失敗——原因不是其他程式，而是 prompt 太長（3 個檔案約 17k token，以往成功的最大約 15.6k）。

改成 18a（Block、BlockCommand）、18b（Pipeline）兩步後就成功了。之後的規格每一步控制在約 15k token 以內。

## 審查與驗收找到的問題

| 步驟 | 問題 | 影響 | 處理 |
|---|---|---|---|
| 18a～18c | 4 個檔案重複 `// File:` 標頭 | 無 | Claude 刪除 |
| （既有問題） | macOS 的「智慧型引號與破折號」：「輸入文字」裡打的 `"` `'` 被換成 `“ ”` `‘ ’`（`--` 換成 —），script 壞掉（bash 不認得彎引號） | **嚴重**：在 App 裡打含引號的 script 或指令都會出錯；拼塊驗收是直接在程式裡建立拼塊，不經過鍵盤，抓不到 | 第一次截圖時發現（117、118 顯示 `“Enter a filename: “`、誤判 not writable）。Claude 在 `VisualTerminalApp.init` 把這個 App 的自動替換關掉（App 自己的設定，比系統設定優先），UI 測試加上檢查：輸出正確、沒有彎引號 |

inkling 的程式和規格逐行相同，驗收第一次就全過。智慧型引號是之前就有的問題，前幾章的 script 剛好沒有引號，到這一章才在截圖裡出現。

## 測試了什麼

- `vt-script-blocks`（**107 項**，全過）：新增第 2c 節（拼塊重組第 25 章 4 題逐字相同、在伺服器上執行）與第 5c 節（用工作區做完 4 題，`read` 用鍵盤輸入回答、結束輸入）；參數的指令（空白加引號、萬用字元、`~`、`-` 開頭照原樣、空的略過、沒有參數和以前相同）；執行 script 時可以輸入回答。
- 回歸：其他 13 個 `-blocks` 驗收、`vt-blocks-probe` 104、`vt-local-probe` 19、`vt-model-probe`、`vt-exercises 8～21、23～25`、單元測試 66/66、App `xcodebuild`，全過。`vt-wildcard-blocks` 寫死 13 種可用萬用字元的拼塊，現在 script 的參數也可以，變成 14 種，更新檢查後通過。

### 實機操作（UI 自動化 `Chapter25Tour`）

2026-12-22 經使用者同意後執行。第一次通過但截圖顯示引號被自動替換（見上表）；修正後重跑，通過（176 秒），截圖 116～118 逐張檢查，畫面正常。

| 截圖 | 內容 |
|---|---|
| 116 | 第 1 題：參數 one two three four，`bash reverse.bash one two three four` 輸出 four three two one |
| 117 | 第 3 題：script 用 read 詢問檔名，輸出紀錄下方出現輸入欄 |
| 118 | 輸入 reverse.bash 後：`reverse.bash is writable`（引號沒有被替換） |

畫面上沒有操作的：參數的萬用字元、第 2、4 題、第 3 題的其他情況。這些由 `vt-script-blocks` 驗收。

## 結論

- 規格逐行指定的小改動，inkling 都一次做對。
- UI 自動化要檢查輸出內容，不只是截圖：這次第一次截圖「通過」，但內容是錯的。
- 本機模型的限制是 prompt 長度：同一台機器、同樣的模型，3 個檔案放在一起會 GPU 記憶體不足，拆開就沒問題。
