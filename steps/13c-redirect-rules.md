請讓 VisualTerminal 的管線支援「錯誤訊息」拼塊（第 18 章用）。**只修改 `Pipeline.swift`**，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

「錯誤訊息」（`BlockKind.errorOutput`）不是一個指令，它的 `command` 是 `2> /dev/null`、`2> err.txt` 或 `2>&1`，要接在**它前面那一塊的指令**後面，中間是一個空白，**不是**管線 `|`。例如：
- 〔列出目錄〕〔錯誤訊息：併入〕〔搜尋 x〕→ `ls 2>&1 | grep -i -F -- x`
- 〔讀取檔案 a〕〔錯誤訊息：存到 err.txt〕〔存到檔案 b〕→ `cat a 2> err.txt > b`

`BlockKind.acceptsErrorOutput: Bool` 已經有了：這一種拼塊後面可以接「錯誤訊息」。

## 1. 新增函式（放在 `segmentParts` 的前面）
```swift
/// 把「錯誤訊息」從一段裡拿出來：main 是其他拼塊，suffixes 是每一塊後面要接的文字（沒有時是空字串）。
/// 位置不對（在最前面、連續兩個、接在不能接的拼塊後面）或沒填完時是 nil
private func splitErrorOutput(_ blocks: [Block]) -> (main: [Block], suffixes: [String])? {
    var main: [Block] = []
    var suffixes: [String] = []
    for (i, block) in blocks.enumerated() {
        if block.kind == .errorOutput {
            guard i > 0, blocks[i - 1].kind.acceptsErrorOutput, let text = block.command else { return nil }
            suffixes[suffixes.count - 1] = " " + text
        } else {
            main.append(block)
            suffixes.append("")
        }
    }
    return (main, suffixes)
}
```

## 2. `segmentParts`
- 第一個參數改名：`private func segmentParts(_ segment: [Block], embedding argument: String? = nil)`。
- 函式最前面加：
```swift
guard let split = splitErrorOutput(segment) else { return nil }
let blocks = split.main
```
  之後原本的檢查都不變（它們看到的 `blocks` 已經沒有「錯誤訊息」）。
- 組指令的迴圈裡 `commands.append(cmd)` 改成 `commands.append(cmd + split.suffixes[index])`。
- 下面算 `bodyCmds` 的地方也要一樣加上 `split.suffixes[index]`（指令是 nil 時仍然是 nil）。

## 3. `pipelineIsWrite`
迴圈裡 `if let last = …` 那一行的下一行加：
```swift
if segment.blocks.contains(where: { $0.kind == .errorOutput && $0.errorMode == .file }) { return true }
```

## 4. `pipelineNormalized`
`else if block.kind == .background { … }` 的後面再加一個分支：`else if block.kind == .errorOutput`，如果 `result.last?.kind.acceptsErrorOutput != true` 就 `continue`（前一塊被刪掉時，它也一起拿掉）。

請輸出完整的 `Pipeline.swift`，前一行寫 `// File: Pipeline.swift`（檔案內容裡不要再重複這一行）。
