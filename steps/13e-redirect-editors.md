請替 VisualTerminal 的「錯誤訊息」「保護檔案」加上參數畫面，並補上「存到檔案」的選項（第 18 章用）。**只修改 `BlockControls.swift`**，其他檔案都不要動，也不要輸出。沒有提到的畫面一律保持原樣。說明文字都用 `.font(.caption)`、`.foregroundStyle(.secondary)`。

## 1. `case .saveToFile`
在「寫入方式」的 Picker（`.pickerStyle(.segmented)`）後面加：
- `if !block.append { Toggle("強制覆蓋（>|），不管「保護檔案」", isOn: binding(\.forceOverwrite)) }`
- `Toggle("錯誤訊息也存進去（2>&1）", isOn: binding(\.includeErrors))`
- `if model.noclobber && !block.append && !block.forceOverwrite {` 說明文字「保護檔案已開啟：檔案已經存在時會顯示錯誤，不會覆蓋。」

## 2. `case .readFile`
在 `pathList(…)` 的後面加：`if block.readMode == .redirect {` 說明文字「由 shell 打開檔案，再當成 cat 的輸入。只能選一個檔案，不能用萬用字元。」

## 3. 新的拼塊
`controls` 的 `switch` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」）。把註解和 `default` 整段拿掉，換成下面 2 個分支。

### `case .errorOutput`
- `Picker("錯誤訊息", selection: binding(\.errorMode))`，選項是 `ErrorMode.allCases`（顯示 `title`），`.pickerStyle(.segmented)`。
- 依 `block.errorMode`：
  - `.discard`：說明「不顯示前一個指令的錯誤訊息。」
  - `.file`：
    - `TextField("錯誤訊息的檔案，例如 errors.txt", text: binding(\.path))`，`.textFieldStyle(.roundedBorder)`，`.accessibilityIdentifier("errorFileField")`
    - `Picker("寫入方式", selection: binding(\.append))`，選項和 `.saveToFile` 的寫法相同：「覆蓋（2>）」是 false、「附加到最後（2>>）」是 true，`.pickerStyle(.segmented)`
  - `.merge`：說明「錯誤訊息和輸出合在一起，後面的過濾才看得到。要一起存到檔案，請用「存到檔案」的選項。」
- 最後說明：「只作用在前一個指令。」

### `case .overwriteGuard`
寫法和 `case .unboundCheck` 相同：
- `Picker("設定", selection: binding(\.noclobberOn))`：「開啟（set -o noclobber）」是 true、「關閉（set +o noclobber）」是 false，`.pickerStyle(.segmented)`
- 說明：`"目前：\(model.noclobber ? "開啟" : "關閉")。開啟後，「存到檔案」不會覆蓋已經存在的檔案；附加（>>）和強制覆蓋（>|）不受影響。"`

請輸出完整的 `BlockControls.swift`，前一行寫 `// File: BlockControls.swift`（檔案內容裡不要再重複這一行）。
