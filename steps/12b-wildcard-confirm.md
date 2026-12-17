VisualTerminal 的刪除、搬移、複製、批次改名用到萬用字元時，確認之前要先列出實際符合的檔案（第 17 章用）。**只修改這 2 個檔案**：`Pipeline.swift`、`WorkspaceModel.swift`，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

已經有：
- `Block.expandWildcards: Bool`、`Block.hasWildcardPath: Bool`、`Block.cleanedPaths: [String]`。
- `ShellSession.matches(_ paths: [String]) async throws -> [String]`：在伺服器上展開這些路徑，回傳實際存在的檔案（只讀取）。

## 一、Pipeline.swift
在檔案最後新增 3 個函式：
```swift
/// 這一行有沒有「會改動檔案，而且路徑用萬用字元」的拼塊
func pipelineNeedsMatches(_ blocks: [Block]) -> Bool {
    blocks.contains { $0.kind.isWrite && $0.expandWildcards && $0.hasWildcardPath }
}

/// 確認之前要列出的路徑；一行有多個指令時是 nil（前面的指令可能會切換目錄或改動檔案，先列出的結果不準）
func pipelineMatchPaths(_ blocks: [Block]) -> [String]? {
    guard pipelineNeedsMatches(blocks), !pipelineIsLine(blocks) else { return nil }
    return blocks.first?.cleanedPaths
}
```
以及 `func matchedFilesSummary(_ files: [String]) -> String`：
- `files` 是空的：回傳 `"沒有符合的檔案。"`。
- 否則第一行是 `"符合的檔案（N 個）："`（N 是全部的數量），接著每個檔名一行，最多列出前 10 個；檔名裡的換行（`"\n"`）換成 `"⏎"`。
- 超過 10 個時，再加一行 `"…還有 M 個"`（M 是沒有列出的數量）。
- 有任何一個檔名以 `-` 開頭時，最後再加一行 `"注意：有檔名以 - 開頭，會被當成選項。"`（檢查全部的檔名，不只前 10 個）。
- 各行用 `"\n"` 連接，最後沒有換行。

## 二、WorkspaceModel.swift
1. 在 `var pendingConfirmation: String?` 的下一行新增：
```swift
private(set) var pendingDetails: String?   // 確認畫面要顯示的「符合的檔案」
private(set) var isPreparing = false       // 正在查詢符合的檔案，還沒跳出確認
```
2. `canRun` 的 `&& !isRunning` 的下一行加 `&& !isPreparing`。
3. `run()` 裡的 `if pipelineIsWrite(blocks) { … }` 整段改成：
```swift
if pipelineIsWrite(blocks) {
    if let cmd = pipelineCommand(blocks) {
        askConfirmation(cmd)
    }
    return
}
```
4. 在 `run()` 的後面新增：
```swift
/// 執行前先確認。路徑有萬用字元時，先問伺服器符合哪些檔案，再跳出確認
private func askConfirmation(_ cmd: String) {
    pendingDetails = nil
    guard pipelineNeedsMatches(blocks) else {
        pendingConfirmation = cmd
        return
    }
    guard let paths = pipelineMatchPaths(blocks), let shell else {
        pendingDetails = "這一行有多個指令，無法先列出符合的檔案。"
        pendingConfirmation = cmd
        return
    }
    let asked = blocks
    isPreparing = true
    Task { [weak self] in
        var details: String
        do {
            details = matchedFilesSummary(try await shell.matches(paths))
        } catch {
            details = "無法列出符合的檔案：" + error.localizedDescription
        }
        guard let self else { return }
        self.isPreparing = false
        guard self.blocks == asked else { return }   // 查詢時拼塊被改掉了：不確認舊的指令
        self.pendingDetails = details
        self.pendingConfirmation = cmd
    }
}
```
5. `confirmRun()` 與 `cancelConfirmation()` 裡，`pendingConfirmation = nil` 的下一行都加 `pendingDetails = nil`。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
