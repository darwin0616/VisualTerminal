請替 VisualTerminal 的拼塊加上正規表示式的參數畫面（第 21 章用）。**只修改 `BlockControls.swift`**，其他檔案都不要動，也不要輸出。沒有提到的畫面一律保持原樣。說明文字都用 `.font(.caption)`、`.foregroundStyle(.secondary)`；`TextField` 都用 `.textFieldStyle(.roundedBorder)`。「選單」是指 `Picker(…) { ForEach(某某.allCases, id: \.self) { mode in Text(mode.title).tag(mode) } }`。

## 1. 新增 `sedControls`
在 `controls` 的後面（同一個 `extension BlockCard` 裡）新增 `@ViewBuilder private var sedControls: some View`，「取代」與「修改檔案內容」共用：
1. `TextField("找", text: binding(\.text))`，`.accessibilityIdentifier("sedFindField")`
2. `TextField("取代成", text: binding(\.replacement))`，`.accessibilityIdentifier("sedReplaceField")`
3. `Toggle("每一行的每一個都換（g）", isOn: binding(\.replaceAll))`
4. `Toggle("不分大小寫（I）", isOn: binding(\.replaceIgnoreCase))`
5. `Toggle("使用正規表示式", isOn: binding(\.replaceRegex))`
6. `block.replaceRegex` 時：選單「種類」（`\.regexSyntax`，`RegexSyntax`，`.pickerStyle(.segmented)`）；`block.regexSyntax == .perl` 時說明「sed 不支援 Perl，請選基本或延伸。」，否則說明「. 任何字元、^ 行首、$ 行尾；換成裡的 & 是找到的文字。基本：\\(…\\) 分組、\\{2,3\\} 次數；延伸：(…)、{2,3}。分組用 \\1、\\2 引用。」（畫面上要看到一個反斜線，所以 Swift 字串裡寫兩個）

## 2. 修改的分支
- `case .search:` 在 `Toggle("使用正規表示式", …)` 的**前面**加 `Toggle("整個單字（-w）", isOn: binding(\.wholeWord))`；在它的**後面**加：`block.useRegex` 時選單「種類」（`\.regexSyntax`，`RegexSyntax`，`.pickerStyle(.segmented)`）。其他（顯示範圍等）不變。
- `case .replace:` 整段換成 `sedControls`。
- `case .rename:` 改成依序：「要找的文字」與「換成」兩個 `TextField`（原本的）；`Toggle("使用正規表示式（Perl）", isOn: binding(\.replaceRegex))`；`if !block.replaceRegex {` 原本的 `Toggle("只換檔名結尾", …)`；`Toggle("每一個都換（g）", isOn: binding(\.renameAll))`；`Toggle("不分大小寫（i）", isOn: binding(\.replaceIgnoreCase))`；`Toggle("只預覽，不改名（-n）", isOn: binding(\.renamePreview))`；然後原本的 `pathList(…)` 與說明文字。
- `case .historyRepeat:` 在 `if case .again(let event)? = block.directoryAction {` 的**前面**加：
  - `Toggle("取代文字（:s/舊/新）", isOn: binding(\.substituteOn))`
  - `block.substituteOn` 時一列 `HStack`：`TextField("舊", text: binding(\.substituteOld))`（`.accessibilityIdentifier("substituteOldField")`）、`Text("→")`、`TextField("新", text: binding(\.substituteNew))`（`.accessibilityIdentifier("substituteNewField")`）
  
  並把裡面的 `Text("會執行：" + found.command)` 改成 `Text(event.applying(to: found.command).map { "會執行：" + $0 } ?? "「\(found.command)」裡沒有要取代的文字")`（其他修飾不變）。

## 3. 新的拼塊
`controls` 的 `switch` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」）。把註解和 `default` 整段拿掉，換成：
```swift
case .editFile:
```
依序：`pathList("要修改的檔案，例如 today、*.conf", addTitle: "加入檔案")`、`sedControls`、說明「會直接改掉檔案的內容，不會留下備份。」

請輸出完整的 `BlockControls.swift`，前一行寫 `// File: BlockControls.swift`（檔案內容裡不要再重複這一行）。
