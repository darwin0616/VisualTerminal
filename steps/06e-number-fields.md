【回饋】參數畫面做好了，但實際要操作課本第 11 章第 3 題（`dd … count=1 bs=100`）時發現一個問題，請修正。**只修改 `PipelineEditorView.swift`**，其他檔案不要動。

## 問題
「複製位元組（dd）」的區塊大小預設是 512，只能用 Stepper 一次加減 1：要改成課本的 100 得按 412 次；常用的 1024、4096 也一樣難設定。次數也是同樣的情況（範圍 1～1000）。

這是上一步規格的錯誤（規格指定只用 Stepper），不是你的錯。

## 要求
- 區塊大小與次數都要能**直接輸入數字**，同時保留 Stepper 的加減按鈕。
- 標籤文字不變：「區塊大小：… bytes（bs）」「次數：…（count）」。
- 輸入框請加上 accessibility identifier：區塊大小 `blockSizeField`、次數 `countField`。
- 範圍不變（區塊大小 1～1048576、次數 1～1000）。輸入超出範圍或不是數字時，不可以讓值變成 0 或負數（指令組裝遇到 0 會回傳 nil，畫面上的「共複製 … bytes」也會錯）。
- 其他畫面都不要改。

請輸出完整的 `PipelineEditorView.swift`，前一行寫 `// File: PipelineEditorView.swift`。
