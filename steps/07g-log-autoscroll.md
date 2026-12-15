【回饋】實際在畫面上操作課本第 12 章時發現一個問題，請修正。**只修改 `OutputLogView.swift`**，其他檔案不要動。

## 問題
輸出紀錄只在「最後一筆的輸出文字」改變時才自動捲到最下面（`.onChange(of: model.log.last?.output)`）。下面這些情況都不會捲動，最新的內容會被切在畫面外：

1. 連續執行兩個**沒有輸出**的指令（例如 `unalias city` 之後執行 `alias`）：兩筆的輸出都是空字串，值沒有改變，新的一筆看不到。
2. 指令結束時多出的「結束碼 0」那一行（`running` 從 true 變成 false，輸出文字沒變）。
3. 執行中出現的輸入欄（`model.acceptsInput` 變成 true，例如 `rm -i` 詢問時）。

## 要求
- 以上 3 種情況，以及原本的「輸出文字改變」，都要捲到最後一筆的最下面（`anchor: .bottom`）。
- 建議做法：另外監看最後一筆的 `id`、最後一筆的 `running`、`model.acceptsInput`，和原本一樣呼叫 `proxy.scrollTo(last.id, anchor: .bottom)`；可以把捲動寫成一個小函式共用。`LogEntry` 不一定是 Equatable，請監看這些個別的值，不要監看整個 `LogEntry`。
- 其他畫面（包括輸入欄、提示字元）都不要改。

請輸出完整的 `OutputLogView.swift`，前一行寫 `// File: OutputLogView.swift`。
