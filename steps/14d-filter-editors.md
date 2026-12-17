請替 VisualTerminal 的過濾拼塊加上參數畫面（第 19 章用）。**只修改 `BlockControls.swift`**，其他檔案都不要動，也不要輸出。沒有提到的畫面一律保持原樣。說明文字都用 `.font(.caption)`、`.foregroundStyle(.secondary)`；`TextField` 都用 `.textFieldStyle(.roundedBorder)`。「選單」是指 `Picker(…) { ForEach(某某.allCases, id: \.self) { mode in Text(mode.title).tag(mode) } }`。

## 1. 現有的拼塊
- `case .search:` 最後加：選單「顯示範圍」（`\.contextMode`，`ContextMode`，`.pickerStyle(.menu)`）；`block.contextMode != .none` 時加 `Stepper("前後行數：\(block.contextLines)", value: binding(\.contextLines), in: 1...100)`。
- `case .replace:` 最後加 `Toggle("每一行的每一個都換（g）", isOn: binding(\.replaceAll))`。
- `case .sort:` 最後加 `Stepper(block.sortColumn == 0 ? "比較：整行" : "比較：從第 \(block.sortColumn) 欄開始（-k\(block.sortColumn)）", value: binding(\.sortColumn), in: 0...50)`。
- `case .countLines, .unique:` 拆成兩個分支：
  - `case .countLines:` 選單「計算」（`\.countMode`，`CountMode`，`.pickerStyle(.segmented)`）。
  - `case .unique:` 選單「方式」（`\.uniqueMode`，`UniqueMode`，`.pickerStyle(.menu)`）；`block.uniqueMode != .sorted` 時加說明「uniq 只比較相鄰的行，通常前面要先接「排序」。」

## 2. 新的拼塊
`controls` 的 `switch` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」）。把註解和 `default` 整段拿掉，換成下面 6 個分支。

### `case .cutColumns`
- `Picker("依據", selection: binding(\.cutByCharacter))`：「分隔字元」是 false、「字元位置（-c）」是 true，`.pickerStyle(.segmented)`。
- 一列 `HStack`：
  - `if !block.cutByCharacter {` `Text("分隔字元")`、`TextField("Tab", text: binding(\.delimiter))`（`.frame(width: 60)`、`.accessibilityIdentifier("delimiterField")`）
  - `Text(block.cutByCharacter ? "第幾個字元" : "第幾欄")`、`TextField("例如 1,3 或 2-7", text: binding(\.columnList))`（`.accessibilityIdentifier("columnListField")`）
- `if !block.cutByCharacter {` 說明「分隔字元只能是一個字元，例如 : 或空白；留空是 Tab。」

### `case .translate`
- 選單「動作」（`\.translateMode`，`TranslateMode`，`.pickerStyle(.segmented)`）。
- `TextField("字元，例如 a-z", text: binding(\.text))`，`.accessibilityIdentifier("translateFromField")`。
- `if block.translateMode == .replace {` `TextField("換成，例如 A-Z", text: binding(\.replacement))`，`.accessibilityIdentifier("translateToField")`。
- 說明「逐字元處理，不是整個單字。a-z 是範圍，\\n 是換行，\\t 是 tab；空白也算一個字元。」（畫面上要看到 `\n` 與 `\t`，所以 Swift 字串裡要寫成 `\\n`、`\\t`）

### `case .compareLines`
- `TextField("要比較的檔案，例如 DICT", text: binding(\.path))`，`.accessibilityIdentifier("compareFileField")`。
- 選單「顯示」（`\.compareMode`，`CompareMode`，`.pickerStyle(.menu)`）。
- 說明「前面的結果和檔案都要先排序，結果才正確。」

### `case .tee`
- `TextField("檔案路徑，例如 temp.txt", text: binding(\.path))`，`.accessibilityIdentifier("teeFileField")`。
- `Picker("寫入方式", selection: binding(\.append))`：「覆蓋」是 false、「附加到最後（-a）」是 true，`.pickerStyle(.segmented)`。
- `if model.noclobber && !block.append {` 說明「「保護檔案」對 tee 沒有作用：檔案已經存在時仍然會覆蓋。」

### `case .onlineUsers`
說明「只有用終端機登入的才會列出；這個 App 的一般指令不算登入，「終端機裝置」拼塊才算。」

### `case .networkInfo`
- 選單「指令」（`\.networkTool`，`NetworkTool`，`.pickerStyle(.segmented)`）。
- 說明「較新的 Linux 可能只有 ip；macOS 只有 ifconfig。」

請輸出完整的 `BlockControls.swift`，前一行寫 `// File: BlockControls.swift`（檔案內容裡不要再重複這一行）。
