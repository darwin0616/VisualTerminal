請讓 VisualTerminal 的工作區記住執行過的指令，並能重複執行（第 16 章）。**只修改 `WorkspaceModel.swift`**，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

已經有：
- `CommandHistory<Item>`（核心）：`init(limit: Int = 1000)`、`mutating func add(_ command: String, item: Item)`、`func find(_ event: HistoryEvent) -> Entry?`（`Entry` 有 `number`、`command`、`item`）、`func listing(_ count: Int? = nil) -> String`、`var limit: Int`。
- `Block.copied() -> Block`：內容相同、id 不同。
- `BlockKind.isAlone: Bool`：整個拼塊區只能有這一塊。
- `DirectoryAction.history(Int?)`、`DirectoryAction.again(HistoryEvent)`。

## 1. LogEntry
在 `var prompt: String? …` 的下一行新增：
```swift
var blocks: [Block] = []   // 執行當時的拼塊，可以放回拼塊區
```

## 2. 歷史紀錄
1. 在 `var nounset = false` 的下一行新增：
```swift
private(set) var history = CommandHistory<[Block]>()
```
2. 新增一個方法（放在 `loadPrompt` 的前面）：
```swift
/// 記住執行的指令與當時的拼塊（歷史紀錄、放回拼塊）。要在執行之前呼叫，history 才會列出自己
private func remember(_ command: String, entryID: UUID) {
    history.add(command, item: blocks)
    if let idx = log.firstIndex(where: { $0.id == entryID }) {
        log[idx].blocks = blocks
    }
}
```
3. 在原本呼叫 `loadPrompt(for: entryID)` 的 3 個地方，緊接在它的下一行呼叫 `remember`，指令是那一筆紀錄的文字：`run()` 裡是 `display`、`executeShellCommand` 是 `cmd`、`executeInBackground` 是 `display`。
4. `executeShellCommand` 結束時更新 `self.variables = shell.variables` 的下一行，更新保留的數量（`HISTSIZE` 變數；沒有設定或不是數字時是 1000，負數代表不限制）：
```swift
let size = self.variables.first { $0.name == "HISTSIZE" }.flatMap { Int($0.value) } ?? 1000
self.history.limit = size < 0 ? Int.max : size
```

## 3. 重複執行
1. `run()` 最前面的 `guard canRun else { return }` 之後、原本的 `if let action = …` 之前加：
```swift
if case .again(let event)? = pipelineAction(blocks) {
    repeatCommand(event)
    return
}
```
2. 新增方法（放在 `run()` 的後面）：
```swift
/// 重複執行舊的指令：把當時的拼塊放回拼塊區再執行，所以寫入與刪除一樣會先確認
private func repeatCommand(_ event: HistoryEvent) {
    guard let found = history.find(event) else {
        var entry = LogEntry(command: event.description, directory: cwdDisplay)
        entry.output = "\(event)：找不到符合的指令（event not found）\n"
        entry.exitCode = 1
        entry.running = false
        log.append(entry)
        return
    }
    blocks = found.item.map { $0.copied() }
    run()
}

/// 把某一筆紀錄當時的拼塊放回拼塊區（不執行）
func reuse(_ id: UUID) {
    guard let entry = log.first(where: { $0.id == id }), !entry.blocks.isEmpty else { return }
    blocks = entry.blocks.map { $0.copied() }
}
```
3. `executeDirectoryAction` 的 `switch action` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」），把註解和 `default` 整段拿掉，換成：
   - `case .history(let count):` 呼叫 `setOutput(history.listing(count), exitCode: 0, to: entryID)`。
   - `case .again:` 只寫 `break`（已經在 `run()` 處理）。

## 4. 加入拼塊的規則（`add(_:)`）
`add(_:)` 裡有 4 個條件列出 `isTerminal`、`.traceExpansion`、`.unboundCheck`、`.directoryStack`，把每一個條件裡的**這 4 項**換成一個 `isAlone`，條件裡的其他項目（`.alias`、`.variable`、`.childShell`）保留：
1. `kind.isConnector` 裡：`if blocks.contains(where: { $0.kind.isAlone }) { return }`
2. `kind == .background` 裡：`$0.kind.isAlone || $0.kind == .alias || $0.kind == .variable || $0.kind == .childShell`
3. `if !before.isEmpty && kind.isAlone {`
4. `if kind.isAlone || kind == .alias || kind == .variable || kind == .childShell {`

請輸出完整的 `WorkspaceModel.swift`，前一行寫 `// File: WorkspaceModel.swift`（檔案內容裡不要再重複這一行）。
