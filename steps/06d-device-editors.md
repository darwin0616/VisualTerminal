前三步完成了 3 種新拼塊（複製位元組 dd、位元組內容 od、終端機裝置）的指令與執行，驗收通過。最後一步替它們做**參數畫面**。**只修改 `PipelineEditorView.swift`**，其他檔案都不要動，也不要輸出。

## 可以使用的 API（已完成，不要修改）
```swift
block.source: String          // 複製位元組的來源（dd 的 if=）
block.path: String            // 複製位元組的目的地（of=）
block.count: Int              // 複製位元組的次數（count=）
block.blockSize: Int          // 複製位元組的區塊大小，位元組（bs=）
block.paths: [String]         // 位元組內容的檔案
block.byteFormat: ByteFormat  // .octal .character .hex，有 title
block.keepOpen: Bool          // 終端機裝置：保持開啟
```
檔案裡已有的輔助函式：`binding(\.欄位)`、`pathList(_:addTitle:)`。

## 一、拿掉暫時的 default
`switch block.kind` 最後的
```swift
        // 【Claude 準備】06a 新增拼塊種類時這個 switch 才能編譯；06d 做參數畫面時會拿掉
        default:
            Text(block.kind.summary).foregroundStyle(.secondary)
```
拿掉，換成下面 3 個 case。原本其他種類的畫面都不要改。

## 二、各拼塊的參數畫面
- **copyBytes**（複製位元組）：
  - `TextField("來源，例如 /dev/zero、/dev/random", text: binding(\.source))`（`.textFieldStyle(.roundedBorder)`）
  - `TextField("目的地檔案，例如 zeroes.txt", text: binding(\.path))`（`.textFieldStyle(.roundedBorder)`）
  - `Stepper("區塊大小：\(block.blockSize) bytes（bs）", value: binding(\.blockSize), in: 1...1_048_576)`
  - `Stepper("次數：\(block.count)（count）", value: binding(\.count), in: 1...1000)`
  - 一行次要顏色小字：「共複製 \(block.blockSize * block.count) bytes。目的地檔案會被覆蓋；不能寫入 /dev/ 底下的裝置。」
- **byteDump**（位元組內容）：
  - `Picker("顯示方式", selection: binding(\.byteFormat))`（segmented，列出 `ByteFormat.allCases` 的 title）
  - `pathList("檔案路徑，例如 zeroes.txt", addTitle: "加入檔案")`
  - 一行次要顏色小字：「每行開頭是位置（八進位）；* 表示和上一行相同、省略不顯示。」
- **terminalDevice**（終端機裝置）：
  - `Toggle("保持開啟，接收其他分頁送來的文字", isOn: binding(\.keepOpen))`
  - 一行次要顏色小字：「會顯示這個分頁的終端機裝置（例如 /dev/pts/0）。在另一個分頁用「輸入文字」＋「存到檔案」，把檔案路徑填成這個裝置，文字就會出現在這裡。按「停止」結束。」

（次要顏色小字的寫法和檔案裡其他地方相同：`.font(.caption)`、`.foregroundStyle(.secondary)`。）

請輸出完整的 `PipelineEditorView.swift`，前一行寫 `// File: PipelineEditorView.swift`。
