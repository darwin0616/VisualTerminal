# 階段 16：正規表示式拼塊（以 linuxfun 第 21 章的例子為驗收標準）

- 日期：2026-12-21
- 模型：inkling-2-mini（Ollama，think=minimal，seed 42，num_ctx 32768）
- 需求原文：[`16a`](../steps/16a-regex-kinds.md)、[`16b`](../steps/16b-regex-commands.md)、[`16c`](../steps/16c-regex-history.md)、[`16d`](../steps/16d-regex-editors.md)
- 完整請求與回覆：[`runs/16-regex-blocks/`](runs/16-regex-blocks/)
- 題目與逐題結果：[`exercises/chapter21.md`](../exercises/chapter21.md)（這一章沒有練習題，用課本 21.2～21.5 的例子分成 11 題）

## 開發過程（真實紀錄）

Claude 寫核心（`RegexScript.substitution` 自動選分隔字元、`HistoryEvent.substitute` 與 `applying(to:)`）、11 題、驗收工具與 UI 測試；inkling 寫拼塊、指令、重複執行的取代與畫面。

| 步驟 | 檔案 | 要求 | 輪次 | 耗時 | 產生 token | 讀入 token | 結果 |
|---|---|---|---|---|---|---|---|
| 16a | BlockKind、BlockOptions | 「修改檔案內容」拼塊與 `RegexSyntax` 的宣告 | 0 | 757.5 秒 | 8589 | 9899 | **編譯成功** |
| 16b | Block、BlockCommand | 欄位與指令（grep -G/-E/-P/-w、sed、sed -i、rename g/i/-n、!…:s/舊/新） | 0 | 996.6 秒 | 11443 | 13037 | **編譯成功** |
| 16c | Pipeline、WorkspaceModel | 只預覽的改名不用確認；在拼塊裡套用歷史取代 | 0 | 1184.8 秒 | 12575 | 12420 | **編譯成功** |
| 16d | BlockControls | 參數畫面 | 0 | 1523.1 秒 | 14399 | 15025 | **編譯成功** |

4 個步驟都在第 0 輪編譯成功，共約 74 分鐘。

## 審查與驗收找到的問題

| 步驟 | 問題 | 影響 | 處理 |
|---|---|---|---|
| 16c | 2 個檔案重複 `// File:` 標頭 | 無 | Claude 刪除 |
| 16d | 取代說明裡的反斜線多寫一倍（畫面會顯示 `\\(`） | 只影響說明文字 | Claude 修正（審查時發現） |

inkling 寫的程式沒有功能上的錯誤。驗收第一次有 2 項沒過，都是 Claude 寫的檢查本身錯了：`(a|b)+` 不含 `/`，分隔字元本來就該是 `/`；「編號沒填」的檢查沒有把預設的編號 1 改成 0。

## 測試了什麼

- `vt-regex-blocks`（**72 項**，全過）：重組 11 題逐字相同、在伺服器上做完 11 題、每種選項的指令與分隔字元、sed 不能用 Perl、不完整的設定；用 WorkspaceTabs 做完 11 題，紀錄顯示取代後的指令；找不到要取代的文字、拼塊裡做不到的取代都不執行並說明原因；只預覽的改名直接執行，修改檔案內容先確認，取消時檔案不變。
- 單元測試 66/66（新增 `RegexScriptTests`：分隔字元、和 sed 的結果一致、歷史取代）。
- 回歸：其他 12 個 `-blocks` 驗收、`vt-blocks-probe` 102、`vt-local-probe` 19、`vt-model-probe`、`vt-exercises 8～21`、App `xcodebuild`，全過。`vt-wildcard-blocks` 寫死 11 種可用萬用字元的拼塊，現在多了「修改檔案內容」變成 12 種，更新檢查後通過。

### 實機操作（UI 自動化 `Chapter21Tour`）

2026-12-21 經使用者同意後執行，第一次就通過（265 秒），截圖 104～109 逐張檢查，畫面正常。

| 截圖 | 內容 |
|---|---|
| 104 | 搜尋：使用正規表示式、種類「基本（BRE）」，`r$` 找到 Fleur、Floor |
| 105 | 取代：分組 `\(....\)-\(..\)-\(..\)` 換成 `\3:\2:\1`，2014-04-01 變成 01:04:2014 |
| 106 | 批次改名：每一個都換（g）＋只預覽（-n），輸出 `rename(aTXT.TXT, atxt.txt)`，檔案沒改 |
| 107 | 修改檔案內容（sed -i）執行前先確認 |
| 108 | 重複執行：開頭是 ls，取代文字 today → aTXT.TXT，預覽「會執行：ls -l aTXT.TXT」 |
| 109 | 取代後執行的是 `ls -l aTXT.TXT` |

畫面上沒有操作的：搜尋的整個單字（-w）與 Perl，取代失敗的訊息，改名的不分大小寫。這些由 `vt-regex-blocks` 驗收。

## 結論

- 這一章的功能大多是在既有拼塊上加選項，規格逐行指定，4 步都一次成功，審查只找到說明文字的小錯。
- 重複執行的取代要讓拼塊和 bash 的結果一致：先用 bash 的規則算出指令，再在拼塊裡套用，兩者不同就不執行。
