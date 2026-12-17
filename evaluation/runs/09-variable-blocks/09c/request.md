請替 VisualTerminal 的管線規則加上「變數」與「子 shell」（第 14 章）。**只修改 `Pipeline.swift`**，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解）一律保持原樣。

## 1. 背景執行的限制
`lineParts` 裡 `if isBackground { … }` 的迴圈中，再加一個檢查：某一段有「變數」或「子 shell」（`$0.kind == .variable || $0.kind == .childShell`）時回傳 nil。背景執行時變數不會留下來，子 shell 也不能輸入。

## 2. `pipelineAcceptsInput`
除了原本的「刪除」與「執行別名」，有「子 shell」（`.childShell`）時也回傳 true。背景執行時仍然一律 false。

## 3. 新增一個函式（放在 `pipelineAcceptsInput` 的後面）
```swift
/// 這一行會設定、匯出或移除的變數名稱（去掉前後空白；不合法的名稱不列入），執行後由工作階段記住它們的值
func pipelineVariableNames(_ blocks: [Block]) -> [String]
```
依序取出 `kind == .variable` 的拼塊的 `variableName`，去掉前後空白，只保留 `ShellSession.isValidVariableName(_:)` 是 true 的。

請輸出完整的 `Pipeline.swift`，前一行寫 `// File: Pipeline.swift`。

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
    return blocks.contains { $0.kind == .remove || ($0.kind == .alias && $0.aliasMode == .run) }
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