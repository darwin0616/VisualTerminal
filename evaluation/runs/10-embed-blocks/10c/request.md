請替 VisualTerminal 的管線規則加上「內嵌 $( )」（第 15 章）。**只修改 `Pipeline.swift`**，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解）一律保持原樣。

## 背景
「內嵌 $( )」（`.embed`）也是連接拼塊，但組裝方式不同：它**左邊整段已經組好的指令**放進 `$( )`，當成右邊那一段第一塊的參數。例如：

- `[指令類型 which passwd] [內嵌] [列出目錄 -l]` → `ls -l $(which passwd)`
- `[切換目錄 /var] [然後] [列出目錄] [內嵌] [輸入文字，沒填]` → `echo $(cd /var ; ls)`
- `[變數 a=1] [然後] [輸入文字 $a] [內嵌] [輸入文字，沒填] [然後] [目前位置]` → `echo $(a=1 ; echo "$a") ; pwd`
- 可以多層：`[目前位置] [內嵌] [列出目錄] [內嵌] [輸入文字，沒填]` → `echo $(ls $(pwd))`

`Block` 已經有 `command(embedding: String?) -> String?`（把參數接在最後；不能接收參數的拼塊會回傳 nil），`command` 等於 `command(embedding: nil)`。

## 1. `segmentParts`
多一個參數：`segmentParts(_ blocks: [Block], embedding argument: String? = nil)`。`argument` 只給這一段的第一塊（`body[0]`）使用：函式裡所有取得 `body` 指令的地方，第一塊改用 `command(embedding: argument)`，其他塊仍用 `command`。`argument` 是 nil 時結果和原本完全相同。

## 2. `lineParts`
兩段以上的部分改成一段一段依序組合（一段的情況不變）。維護兩個變數：`head`（目前組好的整行）與 `trailer`（目前的多行文字）。對每一段 `i`：

1. 這一段的連接拼塊是 `.embed`（只會發生在 `i >= 1`）：
   - `trailer` 不是空字串 → 回傳 nil（多行文字不能放進 `$( )`）。
   - 左邊的任何一段（`segments[0..<i]`）有「子 shell」（`.childShell`）→ 回傳 nil。
   - 用 `segmentParts(segment.blocks, embedding: "$(" + head + ")")` 組這一段；是 nil 就回傳 nil。
   - `head` **換成**這一段的 head，`trailer` 換成這一段的 trailer。
2. 其他情況（第一段，或 `;` `&&` `||`）：照原本的規則取得這一段的 head 與 trailer（單獨一塊「切換目錄」用 `displayCommand`；有「終端機裝置」回傳 nil；其他用 `segmentParts`）。第一段直接放進 `head`；之後的段接上 `" " + 符號 + " " + 這一段的 head`，`trailer` 也接在後面。

最後回傳 `(head, trailer)`。背景執行的檢查、空的段回傳 nil 等其他規則都不變。

## 3. `pipelineVariableNames`
內嵌的子 shell 裡設定的變數不會留下來，所以只看**最後一個 `.embed` 之後**的拼塊；沒有 `.embed` 時看全部（和原本相同）。註解加上這個說明。

請輸出完整的 `Pipeline.swift`，前一行寫 `// File: Pipeline.swift`（檔案內容裡不要再重複這一行）。

【目前專案的檔案】
```swift
// File: Pipeline.swift
// File: Pipeline.swift
// 管線：把多個拼塊組成一條指令，以及跳脫用的小工具
import Foundation
import VisualTerminalCore

func escapeFind(_ s: String) -> String {
    var result = ""
    for ch in s {
        if "\\\\/.*[]^$".contains(ch) {
            result.append("\\")
        }
        result.append(ch)
    }
    return result
}

func escapeReplacement(_ s: String) -> String {
    var result = ""
    for ch in s {
        if ch == "\\" || ch == "/" || ch == "&" {
            result.append("\\")
        }
        result.append(ch)
    }
    return result
}

private func segmentParts(_ blocks: [Block]) -> (head: String, trailer: String)? {
    guard !blocks.isEmpty else { return nil }
    if blocks.contains(where: { $0.kind.isTerminal }) && blocks.count != 1 { return nil }
    if blocks.contains(where: { $0.kind.isSession }) && blocks.count != 1 { return nil }
    var body = blocks
    var sink: Block? = nil
    if let last = blocks.last, last.kind.isSink {
        sink = last
        body = Array(blocks.dropLast())
        guard !body.isEmpty else { return nil }
        guard body[0].kind.isSource, !body[0].kind.isWrite else { return nil }
    } else {
        guard let first = blocks.first, first.kind.isSource else { return nil }
        if first.kind.isWrite {
            guard blocks.count == 1 else { return nil }
        } else {
            guard blocks.dropFirst().allSatisfy({ $0.kind.category == .filter }) else { return nil }
        }
    }
    if sink != nil {
        if body[0].kind.isWrite {
            guard body.count == 1 else { return nil }
        } else {
            guard body.dropFirst().allSatisfy({ $0.kind.category == .filter }) else { return nil }
        }
    } else if body[0].kind.isWrite {
        // already handled above
    }
    var commands: [String] = []
    for block in body {
        guard let cmd = block.command else { return nil }
        commands.append(cmd)
    }
    if let sink {
        guard let sinkCmd = sink.command else { return nil }
        commands.append(sinkCmd)
    }
    var result = commands.joined(separator: " | ")
    // 有 saveToFile 時，body 與 sink 之間是空白而非管線
    if let sink {
        let bodyCmds = body.compactMap { $0.command }
        guard bodyCmds.count == body.count else { return nil }
        guard let sinkCmd = sink.command else { return nil }
        result = bodyCmds.joined(separator: " | ") + " " + sinkCmd
    }
    return (result, body.first?.heredocTrailer ?? "")
}

struct PipelineSegment {
    var connector: BlockKind?
    var blocks: [Block]
}

func pipelineSegments(_ blocks: [Block]) -> [PipelineSegment] {
    var segments: [PipelineSegment] = []
    var current: [Block] = []
    var currentConnector: BlockKind? = nil
    for block in blocks {
        if block.kind == .background { continue }
        if block.kind.isConnector {
            segments.append(PipelineSegment(connector: currentConnector, blocks: current))
            current = []
            currentConnector = block.kind
        } else {
            current.append(block)
        }
    }
    segments.append(PipelineSegment(connector: currentConnector, blocks: current))
    if segments.isEmpty {
        return [PipelineSegment(connector: nil, blocks: [])]
    }
    return segments
}

func pipelineRunsInBackground(_ blocks: [Block]) -> Bool {
    blocks.last?.kind == .background
}

func pipelineIsLine(_ blocks: [Block]) -> Bool {
    pipelineSegments(blocks).count > 1
}

func activeSegmentRange(_ blocks: [Block]) -> Range<Int> {
    var start = 0
    for (i, block) in blocks.enumerated() where block.kind.isConnector {
        start = i + 1
    }
    var end = blocks.count
    if blocks.last?.kind == .background { end -= 1 }
    return start..<end
}

private func lineParts(_ blocks: [Block]) -> (head: String, trailer: String)? {
    guard !blocks.isEmpty else { return nil }
    // 【Claude 修正】08c 只檢查最後一塊，中間另外有「背景執行」時會被忽略
    if blocks.dropLast().contains(where: { $0.kind == .background }) { return nil }
    let segments = pipelineSegments(blocks)
    for segment in segments where segment.blocks.isEmpty {
        return nil
    }
    let isBackground = blocks.last?.kind == .background
    if isBackground {
        for segment in segments {
            if segment.connector == .thenAlways { return nil }
            if segment.blocks.contains(where: { $0.kind.isTerminal }) { return nil }
            if segment.blocks.contains(where: { $0.kind == .variable || $0.kind == .childShell }) { return nil }
        }
    }
    var heads: [String] = []
    var trailers: [String] = []
    if segments.count == 1 {
        guard let parts = segmentParts(segments[0].blocks) else { return nil }
        heads = [parts.head]
        trailers = [parts.trailer]
    } else {
        for segment in segments {
            if segment.blocks.count == 1, segment.blocks[0].kind == .changeDirectory {
                guard let cmd = segment.blocks[0].displayCommand else { return nil }
                heads.append(cmd)
                trailers.append("")
                continue
            }
            if segment.blocks.contains(where: { $0.kind.isTerminal }) { return nil }
            guard let parts = segmentParts(segment.blocks) else { return nil }
            heads.append(parts.head)
            trailers.append(parts.trailer)
        }
    }
    var head = heads[0]
    for i in 1..<segments.count {
        guard let symbol = segments[i].connector?.connectorSymbol else { return nil }
        head += " " + symbol + " " + heads[i]
    }
    return (head, trailers.joined())
}

func pipelineRunCommand(_ blocks: [Block]) -> String? {
    guard let parts = lineParts(blocks) else { return nil }
    return parts.head + parts.trailer
}

func pipelineCommand(_ blocks: [Block]) -> String? {
    guard let parts = lineParts(blocks) else { return nil }
    var head = parts.head
    if blocks.last?.kind == .background {
        head += " &"
    }
    return head + parts.trailer
}

func pipelineIsDestructive(_ blocks: [Block]) -> Bool {
    blocks.contains { $0.kind == .remove }
}

func pipelineNormalized(_ blocks: [Block]) -> [Block] {
    var result: [Block] = []
    for block in blocks {
        if block.kind.isConnector {
            if result.isEmpty || result.last?.kind.isConnector == true { continue }
        } else if block.kind == .background {
            if result.isEmpty || result.last?.kind.isConnector == true { continue }
        }
        result.append(block)
    }
    return result
}

func pipelineIsWrite(_ blocks: [Block]) -> Bool {
    for segment in pipelineSegments(blocks) {
        guard let first = segment.blocks.first else { continue }
        if first.kind.isWrite { return true }
        if let last = segment.blocks.last, last.kind.isSink { return true }
    }
    return false
}

/// 整條管線是「終端機裝置」：要用終端機裝置（pty）執行
func pipelineIsTerminal(_ blocks: [Block]) -> Bool {
    blocks.count == 1 && blocks[0].kind.isTerminal
}

/// 執行時保持鍵盤輸入開啟，讓使用者回答詢問：
/// 刪除（rm -i，或 rm 的別名是 rm -i）、執行別名（別名的內容可能會詢問）
func pipelineAcceptsInput(_ blocks: [Block]) -> Bool {
    if pipelineRunsInBackground(blocks) { return false }
    return blocks.contains { $0.kind == .remove || $0.kind == .childShell || ($0.kind == .alias && $0.aliasMode == .run) }
}

/// 這一行會設定、匯出或移除的變數名稱（去掉前後空白；不合法的名稱不列入），執行後由工作階段記住它們的值
func pipelineVariableNames(_ blocks: [Block]) -> [String] {
    var names: [String] = []
    for block in blocks where block.kind == .variable {
        let name = block.variableName.trimmingCharacters(in: .whitespacesAndNewlines)
        if ShellSession.isValidVariableName(name) {
            names.append(name)
        }
    }
    return names
}

func pipelineAction(_ blocks: [Block]) -> DirectoryAction? {
    guard blocks.count == 1 else { return nil }
    return blocks[0].directoryAction
}

func pipelineDisplay(_ blocks: [Block]) -> String? {
    if pipelineAction(blocks) != nil {
        return blocks.first?.displayCommand
    }
    return pipelineCommand(blocks)
}
```

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。