請替 VisualTerminal 新增 7 種拼塊的參數畫面（第 20 章用）。**只修改 `BlockControls.swift`**，其他檔案都不要動，也不要輸出。沒有提到的畫面一律保持原樣。說明文字都用 `.font(.caption)`、`.foregroundStyle(.secondary)`；`TextField` 都用 `.textFieldStyle(.roundedBorder)`。「選單」是指 `Picker(…) { ForEach(某某.allCases, id: \.self) { mode in Text(mode.title).tag(mode) } }`。

`controls` 的 `switch` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」）。把註解和 `default` 整段拿掉，換成下面的分支。

### `case .findFiles:` 只寫一行 `findControls`
內容很長，所以另外寫成 `@ViewBuilder private var findControls: some View`，放在 `controls` 的後面（同一個 `extension BlockCard` 裡），依序是：
1. `pathList("從哪裡開始找，例如 ~、/etc（留空是目前位置）", addTitle: "加入位置")`
2. `TextField("名稱，例如 *.conf（留空是全部）", text: binding(\.text))`，`.accessibilityIdentifier("findNameField")`
3. `Toggle("不分大小寫（-iname）", isOn: binding(\.ignoreCase))`
4. `Toggle("名稱不加引號，讓 shell 先展開", isOn: binding(\.expandPattern))`；`block.expandPattern` 時加說明「目前位置有符合的檔案時，shell 會先換成那些檔名，結果會不同，甚至語法錯誤。一般不要打開。」
5. 選單「類型」（`\.findType`，`FindType`，`.pickerStyle(.segmented)`）
6. 選單「修改時間」（`\.findTimeMode`，`FindTimeMode`，`.pickerStyle(.segmented)`）
7. `block.findTimeMode == .dates` 時：
   - `Toggle("晚於", isOn: binding(\.useStart))`，`block.useStart` 時加 `DatePicker("晚於", selection: binding(\.startTime), displayedComponents: [.date, .hourAndMinute])`
   - `Toggle("不晚於", isOn: binding(\.useEnd))`，`block.useEnd` 時加 `DatePicker("不晚於", selection: binding(\.endTime), displayedComponents: [.date, .hourAndMinute])`
8. `block.findTimeMode == .files` 時：
   - `TextField("比這個檔案新（-newer）", text: binding(\.newerFile))`，`.accessibilityIdentifier("newerFileField")`
   - `TextField("不比這個檔案新（! -newer）", text: binding(\.olderFile))`，`.accessibilityIdentifier("olderFileField")`
9. 選單「對每個檔案」（`\.findAction`，`FindAction`，`.pickerStyle(.segmented)`）
10. `block.findAction == .copy || block.findAction == .move` 時：
    - `TextField(block.findAction == .copy ? "複製到哪個目錄，例如 ~/backup" : "移到哪個目錄，或新檔名，例如 {}l", text: binding(\.path))`，`.accessibilityIdentifier("findTargetField")`
    - 說明「{} 代表找到的檔案（包含路徑），例如 {}l 會把 one.htm 改名成 one.html。沒有 {} 時當成目錄，目錄要先存在。」
11. `block.findAction != .list` 時：
    - `Toggle("逐一詢問（-ok）：執行時在輸出紀錄下方回答 y 或 n", isOn: binding(\.askEach))`
    - 說明「執行前會先列出找到的檔案。目錄要用「類型」排除，cp 與 rm 不能處理目錄。」

### `case .locateFiles:`
- `TextField("檔名或路徑的一部分，例如 hosts", text: binding(\.text))`，`.accessibilityIdentifier("locateField")`
- `Toggle("不分大小寫（-i）", isOn: binding(\.ignoreCase))`
- `TextField("索引檔（留空是系統索引）", text: binding(\.indexFile))`，`.accessibilityIdentifier("indexFileField")`
- 說明「locate 查的是索引，不是磁碟，所以找不到剛建立的檔案，要先「建立索引」。」

### `case .updateIndex:`
- `TextField("索引檔，例如 ~/my.db（留空是系統索引，需要 root）", text: binding(\.indexFile))`，`.accessibilityIdentifier("indexFileField")`
- `if !block.indexFile.trimmingCharacters(in: .whitespaces).isEmpty {` `TextField("要收錄的目錄（留空是家目錄）", text: binding(\.source))`，`.accessibilityIdentifier("indexRootField")`，加說明「索引檔如果已經存在會被覆蓋。「快速尋找」要填同一個索引檔。」

### `case .compress, .decompress:`
- 選單「格式」（`\.compressTool`，`CompressTool`，`.pickerStyle(.segmented)`）
- `pathList(block.kind == .compress ? "要壓縮的檔案，例如 text.txt" : "壓縮檔，例如 text.txt.gz", addTitle: "加入檔案")`
- `Toggle("保留原本的檔案（-k）", isOn: binding(\.keepOriginal))`
- `if !block.keepOriginal {` 說明，壓縮是「壓縮後，原本的檔案會換成 .gz 或 .bz2。」，解壓縮是「解壓縮後，壓縮檔會換成原本的檔案。」

### `case .showDate:`
- 選單「顯示」（`\.dateMode`，`DateMode`，`.pickerStyle(.menu)`）
- `block.dateMode == .custom` 時：`TextField("格式，例如 %A %d-%m-%Y", text: binding(\.text))`，`.accessibilityIdentifier("dateFormatField")`，加說明「%Y 年、%m 月、%d 日、%H 時、%M 分、%S 秒、%A 星期」
- `block.dateMode == .convert` 時：`TextField("從 1970 年開始的秒數", text: binding(\.unixSeconds))`，`.accessibilityIdentifier("unixSecondsField")`，加說明「macOS 的 date 沒有 -d 選項。」
- 最後固定加說明「這是伺服器的時間，時區可能和這台 Mac 不同。」

### `case .calendar:`
- 選單「範圍」（`\.calendarMode`，`CalendarMode`，`.pickerStyle(.segmented)`）
- `block.calendarMode == .month` 時：`Stepper("月：\(block.calendarMonth)", value: binding(\.calendarMonth), in: 1...12)`
- `block.calendarMode != .current` 時：一列 `HStack`，`Text("年")` 與 `TextField("年", value: binding(\.calendarYear), format: .number.grouping(.never))`（`.frame(width: 80)`、`.accessibilityIdentifier("calendarYearField")`）

請輸出完整的 `BlockControls.swift`，前一行寫 `// File: BlockControls.swift`（檔案內容裡不要再重複這一行）。
