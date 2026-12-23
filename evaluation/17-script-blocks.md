# 階段 17：script 拼塊（以 linuxfun 第 23 章練習為驗收標準）

- 日期：2026-12-21
- 模型：inkling-2-mini（Ollama，think=minimal，seed 42，num_ctx 32768）
- 需求原文：[`17a`](../steps/17a-script-kinds.md)、[`17b`](../steps/17b-script-commands.md)、[`17c`](../steps/17c-script-source.md)、[`17d`](../steps/17d-script-editors.md)
- 完整請求與回覆：[`runs/17-script-blocks/`](runs/17-script-blocks/)
- 題目與逐題結果：[`exercises/chapter23.md`](../exercises/chapter23.md)
- 第 22 章（vi）是全螢幕的編輯器，練習都是按鍵，不適合用拼塊組指令，所以先跳過。

## 開發過程（真實紀錄）

Claude 寫核心（`ShellSession.runLine(…, sourcing:)`：source 前記下所有變數，結束時回報新增、改變或移除的；練習的 `.source` 步驟）、7 題、測試伺服器加裝 ksh、驗收工具與 UI 測試；inkling 寫拼塊、指令、source 的執行路徑與畫面。

| 步驟 | 檔案 | 要求 | 輪次 | 耗時 | 產生 token | 讀入 token | 結果 |
|---|---|---|---|---|---|---|---|
| 17a | BlockKind、BlockOptions | 「變更權限」「執行 script」與 3 組選項的宣告 | 0 | 849.3 秒 | 9458 | 10468 | **編譯成功** |
| 17b | Block、BlockCommand | 欄位與指令（chmod、./、bash、bash -x、source、.） | 0 | 976.5 秒 | 11900 | 13269 | **編譯成功** |
| 17c | Pipeline、WorkspaceModel | source 與 . 要記住變數 | 0 | 1026.3 秒 | 11378 | 12850 | **編譯成功** |
| 17d | BlockControls | 參數畫面 | 0 | 1548.5 秒 | 14915 | 15497 | **編譯成功** |

4 個步驟都在第 0 輪編譯成功，共約 73 分鐘。

## 審查與驗收找到的問題

| 步驟 | 問題 | 影響 | 處理 |
|---|---|---|---|
| 17c | 2 個檔案重複 `// File:` 標頭 | 無 | Claude 刪除 |

inkling 的程式和規格逐行相同，驗收第一次就全過。

測試伺服器重建時，Docker 沒有用上快取，SSH 主機金鑰改變了；把舊容器的金鑰複製到新容器，指紋和原來相同。做法寫在 [`testserver/README.md`](../testserver/README.md)。

## 測試了什麼

- `vt-script-blocks`（**68 項**，全過）：重組 7 題逐字相同、在伺服器上做完 7 題、每種選項的指令（chmod 的誰／動作／權限、- 開頭的檔名、5 種執行方式）、不完整的設定、分類；用 WorkspaceTabs 做完 7 題，source 之後畫面上有 var33、var42。
- source 的各種改變：改變、匯出、移除、新增有空白的值、script 裡的 cd 都記住；shell 內部的變數（`BASH*`、`_`、`PIPESTATUS`…）不記住；管線裡的 source（子 shell）、直接執行、用 bash 執行都不記住；`source … && echo` 記住；找不到 script 時顯示錯誤。
- 變更權限執行前確認，取消時權限不變；執行 script 後面可以接過濾，變更權限不行。
- 回歸：其他 13 個 `-blocks` 驗收、`vt-blocks-probe` 104、`vt-local-probe` 19、`vt-model-probe`、`vt-exercises 8～21、23`、單元測試 66/66、App `xcodebuild`，全過。`vt-wildcard-blocks` 寫死 12 種可用萬用字元的拼塊，現在多了「變更權限」變成 13 種，更新檢查後通過。

### 實機操作（UI 自動化 `Chapter23Tour`）

2026-12-21 經使用者同意後執行，第一次就通過（320 秒），截圖 110～115 逐張檢查，畫面正常。

| 截圖 | 內容 |
|---|---|
| 110 | 變更權限：`chmod +x first.bash` 執行前先確認 |
| 111 | 第 1 題：直接執行 `./first.bash`，輸出 Antwerp |
| 112 | 第 3 題：第一行是 `#!/bin/ksh`，實際由 `/bin/ksh` 執行 |
| 113 | 第 4 題：`./second.bash` 輸出 300 400，之後 `echo "[$var33 $var42]"` 是空的 |
| 114 | 第 5 題：`source second.bash` 之後是 `[300 400]` |
| 115 | 23.7：`bash -x second.bash` 每一行前面先顯示 `+ 指令` |

畫面上沒有操作的：chmod 的誰與設成（=）、`.`、用 bash 執行、source 的改變／移除與 cd、管線裡的 source。這些由 `vt-script-blocks` 驗收。

## 第 24 章（2026-12-22，沒有新拼塊）

第 24 章 scripting loops 的 6 題都是寫 script（for、while、until、if）。使用者決定這一章不加拼塊，只用現有的「輸入文字」「存到檔案」「執行 script」完成，沒有交給 inkling。

- `vt-exercises 24` 6/6；`vt-script-blocks` 加上第 2b 節（拼塊重組 6 題逐字相同、在伺服器上執行）與第 5b 節（用工作區做完 6 題），共 **88 項**全過。
- 第 2 題輸出 17000 行，工作區的紀錄超過 20 萬字時會截斷（App 原本的設計，避免畫面卡住），所以第 5b 節只檢查開頭、結束碼與截斷的說明。
- 題目見 [`exercises/chapter24.md`](../exercises/chapter24.md)。

## 第 26 章（2026-12-23，沒有新拼塊）

第 26 章 more scripting 的 5 題（read 兩個數字用 let 計算、範圍檢查、恭喜、shopt nocasematch 的 case、看 /etc/init.d 的系統 script）同樣只用現有拼塊完成，沒有交給 inkling。

- `vt-exercises 26` 5/5；`vt-script-blocks` 加上第 2d 節（拼塊重組 5 題逐字相同、在伺服器上執行）與第 5d 節（用工作區做完 5 題，兩次 read 一行一行回答），共 **124 項**全過。
- 題目見 [`exercises/chapter26.md`](../exercises/chapter26.md)。

## 結論

- 這一章最難的是 source：App 的每個指令都是新的 `bash -c`，事先不知道 script 會設定哪些變數。核心改成執行前記下全部變數、結束時比對，結果由 bash 決定，所以管線裡的 source 不會記住，和真的 shell 相同。
- 規格逐行指定的步驟，inkling 都一次做對。
