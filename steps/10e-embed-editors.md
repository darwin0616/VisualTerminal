請替 VisualTerminal 的 2 種新拼塊加上參數畫面（第 15 章）。**只修改 `BlockControls.swift`**，其他檔案都不要動，也不要輸出。沒有提到的畫面一律保持原樣。

`controls` 的 `switch` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」）。把註解和 `default` 整段拿掉，換成下面 2 個分支。說明文字都用 `.font(.caption)`、`.foregroundStyle(.secondary)`。

### `case .embed`
- 說明：「左邊整段先在子 shell 執行，輸出當成右邊指令的參數，例如 ls -l $(which passwd)。右邊可以接「輸入文字」「列出目錄」「讀取檔案」「檔案類型」。子 shell 裡的切換目錄與變數不會影響外面。」

### `case .unboundCheck`
- `Picker("設定", selection: binding(\.nounsetOn))`，兩個選項：`Text("開啟（set -u）").tag(true)`、`Text("關閉（set +u）").tag(false)`，`.pickerStyle(.segmented)`。
- 說明：`"目前：\(model.nounset ? "開啟" : "關閉")。開啟後，使用不存在的變數時會顯示 unbound variable 並停止，不會代入空白。"`

請輸出完整的 `BlockControls.swift`，前一行寫 `// File: BlockControls.swift`（檔案內容裡不要再重複這一行）。
