VisualTerminal 的「重複執行」拼塊新增了取代文字（`!l:s/1/3`）；「批次改名」新增了只預覽（`rename -n`）。**只修改這 2 個檔案**：`Pipeline.swift`、`WorkspaceModel.swift`，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

已經有的東西：
- `HistoryEvent.substitute(HistoryEvent, String, String)`；`HistoryEvent.applying(to command: String) -> String?`：套用到找到的指令（取代時換掉第一個舊文字，找不到是 nil；其他事件回傳原本的指令）
- `Block.renamePreview: Bool`
- `pipelineDisplay(_:)`（原本就有）

## 一、Pipeline.swift
1. `pipelineIsWrite` 的 `if first.kind.isWrite { return true }` 改成 `if first.kind.isWrite && !(first.kind == .rename && first.renamePreview) { return true }`（只預覽不會改名，不用確認）。
2. 在檔案最後新增：
```swift
/// 重複執行的取代（!l:s/1/3）：依序看每一個拼塊，每個拼塊依序看這些文字欄位：
/// paths 的每一個、path、text、replacement、source。
/// 第一個包含 old 的欄位，把其中第一個 old 換成 new，其他都不變；都沒有包含時是 nil。回傳的拼塊都用 copied()
func blocksSubstituting(_ blocks: [Block], _ old: String, _ new: String) -> [Block]?
```
（`old` 是空的回傳 nil。只換一個地方，換完就停。）

## 二、WorkspaceModel.swift（只改 `repeatCommand`）
1. 原本「找不到」時新增紀錄的 4 行（`LogEntry`、`output`、`exitCode = 1`、`running = false`、`log.append`）改寫成一個新的私有函式 `private func logFailure(_ command: String, _ message: String)`，`output` 是 `message + "\n"`，原本的地方改成呼叫它：`logFailure(event.description, "\(event)：找不到符合的指令（event not found）")`。
2. 找到之後、`blocks = found.item.map { $0.copied() }` 之前，加上：
```swift
if case .substitute(_, let old, let new) = event {
    guard let target = event.applying(to: found.command) else {
        logFailure(event.description, "\(event)：「\(found.command)」裡沒有「\(old)」（substitution failed）")
        return
    }
    guard let changed = blocksSubstituting(found.item, old, new), pipelineDisplay(changed) == target else {
        logFailure(event.description, "\(event)：無法在拼塊裡套用這個取代，結果應該是「\(target)」")
        return
    }
    blocks = changed
    run()
    return
}
```

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
