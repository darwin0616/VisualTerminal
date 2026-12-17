VisualTerminal 的「尋找檔案」拼塊（`BlockKind.findFiles`）可以對找到的檔案執行複製、移動、刪除。執行前要先列出會改動哪些檔案，再請使用者確認。**只修改這 3 個檔案**：`Pipeline.swift`、`WorkspaceModel.swift`、`BlockCard.swift`，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

已經有的東西：
- `Block.findChangesFiles`：是「尋找檔案」而且動作不是只列出
- `Block.changesFiles`：會改動檔案（包含原本的 `kind.writesFile`）
- `Block.deletesFiles`：會刪除檔案（包含原本的 `.remove`）
- `Block.asksEachFile`：執行時會對每個檔案詢問 y 或 n
- `Block.findListCommand: String?`：只列出會改動的檔案的指令
- `ShellSession.found(_ command: String) async throws -> [String]`：執行上面的指令，回傳檔案清單

## 一、Pipeline.swift
1. `splitErrorOutput` 的 `guard i > 0, blocks[i - 1].kind.acceptsErrorOutput, …` 加一個條件 `!blocks[i - 1].asksEachFile`（詢問的文字是錯誤輸出，丟掉就看不到）。
2. `pipelineIsDestructive` 改成 `blocks.contains { $0.deletesFiles }`。
3. `pipelineIsWrite`：`if segment.blocks.contains(where: { $0.kind == .tee }) { return true }` 的下一行加 `if segment.blocks.contains(where: { $0.findChangesFiles }) { return true }`。
4. `pipelineAcceptsInput` 的條件加上 `|| $0.asksEachFile`。
5. `pipelineNeedsMatches` 改成：
```swift
blocks.contains { $0.findChangesFiles || ($0.kind.isWrite && $0.expandWildcards && $0.hasWildcardPath) }
```
6. `pipelineMatchPaths`：原本的 `guard` 之後、`return` 之前，加 `if blocks.first?.findChangesFiles == true { return nil }`。
7. 在 `pipelineMatchPaths` 的後面新增：
```swift
/// 「尋找檔案」要改動檔案時，確認之前先列出檔案的指令；一行有多個指令時是 nil
func pipelineFindListCommand(_ blocks: [Block]) -> String? {
    guard !pipelineIsLine(blocks) else { return nil }
    return blocks.first?.findListCommand
}
```

## 二、WorkspaceModel.swift（只改 `askConfirmation`）
- `guard let paths = pipelineMatchPaths(blocks), let shell else { … }` 改成：先取得 `let paths = pipelineMatchPaths(blocks)` 與 `let listCommand = pipelineFindListCommand(blocks)`，再 `guard let shell, paths != nil || listCommand != nil else { … }`（`else` 裡面不變）。
- `details = matchedFilesSummary(try await shell.matches(paths))` 改成：`listCommand` 有值時用 `try await shell.found(listCommand)`，否則用 `try await shell.matches(paths ?? [])`，再交給 `matchedFilesSummary`。
- 其他（`isPreparing`、拼塊被改掉時不確認、錯誤處理）都不變。

## 三、BlockCard.swift（只改標題旁邊的標籤）
`if block.kind.writesFile {` 改成 `if block.changesFiles {`；裡面的 `if block.kind == .remove {` 改成 `if block.deletesFiles {`。

請輸出完整的 3 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
