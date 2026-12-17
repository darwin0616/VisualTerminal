VisualTerminal 新增了會寫檔的過濾拼塊「同時存檔」（`BlockKind.tee`），執行前也要先確認；另外「錯誤訊息」拼塊前面不要畫箭頭。**只修改這 4 個檔案**：`Pipeline.swift`、`PipelineEditorView.swift`、`BlockPaletteView.swift`、`BlockCard.swift`，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

`BlockKind.writesFile: Bool` 已經有了：`isWrite` 的拼塊與 `tee` 是 true。

## 一、Pipeline.swift（只改 `pipelineIsWrite`）
`if segment.blocks.contains(where: { $0.kind == .errorOutput && $0.errorMode == .file }) { return true }` 的下一行加：
```swift
if segment.blocks.contains(where: { $0.kind == .tee }) { return true }
```

## 二、PipelineEditorView.swift
`let hideArrow = …` 的條件最後再加 `|| next.kind == .errorOutput`（它是前一個指令的設定，不是管線的下一步）。

## 三、BlockPaletteView.swift
`if kind.isWrite {` 改成 `if kind.writesFile {`。

## 四、BlockCard.swift
`if block.kind.isWrite {` 改成 `if block.kind.writesFile {`。

請輸出完整的 4 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
