VisualTerminal 的「執行 script」拼塊（`.runScript`）執行時，script 可能用 `read` 詢問，要能用鍵盤輸入回答。**只修改 `Pipeline.swift`**，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

`pipelineAcceptsInput` 的 `blocks.contains { … }` 條件最後加上 `|| $0.kind == .runScript`（script 可能用 read 詢問，執行時要能輸入回答）。

請輸出完整的 1 個檔案，前一行寫 `// File: Pipeline.swift`（檔案內容裡不要再重複這一行）。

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

/// 把「錯誤訊息」從一段裡拿出來：main 是其他拼塊，suffixes 是每一塊後面要接的文字（沒有時是空字串）。
/// 位置不對（在最前面、連續兩個、接在不能接的拼塊後面）或沒填完時是 nil
private func splitErrorOutput(_ blocks: [Block]) -> (main: [Block], suffixes: [String])? {
    var main: [Block] = []
    var suffixes: [String] = []
    for (i, block) in blocks.enumerated() {
        if block.kind == .errorOutput {
            guard i > 0, blocks[i - 1].kind.acceptsErrorOutput, !blocks[i - 1].asksEachFile, let text = block.command else { return nil }
            suffixes[suffixes.count - 1] = " " + text
        } else {
            main.append(block)
            suffixes.append("")
        }
    }
    return (main, suffixes)
}

private func segmentParts(_ segment: [Block], embedding argument: String? = nil) -> (head: String, trailer: String)? {
    guard let split = splitErrorOutput(segment) else { return nil }
    let blocks = split.main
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
    for (index, block) in body.enumerated() {
        let cmd = index == 0 ? block.command(embedding: argument) : block.command
        guard let cmd else { return nil }
        commands.append(cmd + split.suffixes[index])
    }
    if let sink {
        guard let sinkCmd = sink.command else { return nil }
        commands.append(sinkCmd)
    }
    var result = commands.joined(separator: " | ")
    // 有 saveToFile 時，body 與 sink 之間是空白而非管線
    if let sink {
        let bodyCmds = body.enumerated().compactMap { index, block in
            let cmd = index == 0 ? block.command(embedding: argument) : block.command
            return cmd.map { $0 + split.suffixes[index] }
        }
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
    // 【Claude 修正】10c 漏掉「只有一段時照原本處理」：單獨的終端機裝置要能執行，單獨的切換目錄不能加 &
    if segments.count == 1 { return segmentParts(segments[0].blocks) }
    var head = ""
    var trailer = ""
    for (i, segment) in segments.enumerated() {
        if i >= 1 && segment.connector == .embed {
            // 內嵌：左邊整段組好的指令放進 $( )，當成這一段第一塊的參數
            if !trailer.isEmpty { return nil }
            if segments[0..<i].contains(where: { $0.blocks.contains(where: { $0.kind == .childShell }) }) { return nil }
            guard let parts = segmentParts(segment.blocks, embedding: "$(" + head + ")") else { return nil }
            head = parts.head
            trailer = parts.trailer
            continue
        }
        if segment.blocks.count == 1, segment.blocks[0].kind == .changeDirectory {
            guard let cmd = segment.blocks[0].displayCommand else { return nil }
            if i == 0 {
                head = cmd
                trailer = ""
            } else {
                guard let symbol = segment.connector?.connectorSymbol else { return nil }
                head += " " + symbol + " " + cmd
            }
            continue
        }
        if segment.blocks.contains(where: { $0.kind.isTerminal }) { return nil }
        guard let parts = segmentParts(segment.blocks) else { return nil }
        if i == 0 {
            head = parts.head
            trailer = parts.trailer
        } else {
            guard let symbol = segment.connector?.connectorSymbol else { return nil }
            head += " " + symbol + " " + parts.head
            trailer += parts.trailer
        }
    }
    return (head, trailer)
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
    blocks.contains { $0.deletesFiles }
}

func pipelineNormalized(_ blocks: [Block]) -> [Block] {
    var result: [Block] = []
    for block in blocks {
        if block.kind.isConnector {
            if result.isEmpty || result.last?.kind.isConnector == true { continue }
        } else if block.kind == .background {
            if result.isEmpty || result.last?.kind.isConnector == true { continue }
        } else if block.kind == .errorOutput {
            if result.last?.kind.acceptsErrorOutput != true { continue }
        }
        result.append(block)
    }
    return result
}

func pipelineIsWrite(_ blocks: [Block]) -> Bool {
    for segment in pipelineSegments(blocks) {
        guard let first = segment.blocks.first else { continue }
        if first.kind.isWrite && !(first.kind == .rename && first.renamePreview) { return true }
        if let last = segment.blocks.last, last.kind.isSink { return true }
        if segment.blocks.contains(where: { $0.kind == .errorOutput && $0.errorMode == .file }) { return true }
        if segment.blocks.contains(where: { $0.kind == .tee }) { return true }
        if segment.blocks.contains(where: { $0.findChangesFiles }) { return true }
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
    return blocks.contains { $0.kind == .remove || $0.kind == .childShell || ($0.kind == .alias && $0.aliasMode == .run) || $0.asksEachFile }
}

/// 這一行會設定、匯出或移除的變數名稱（去掉前後空白；不合法的名稱不列入），執行後由工作階段記住它們的值
/// 內嵌的子 shell 裡設定的變數不會留下來，所以只看最後一個「內嵌」之後的拼塊
func pipelineVariableNames(_ blocks: [Block]) -> [String] {
    var start = 0
    for (i, block) in blocks.enumerated() where block.kind == .embed {
        start = i + 1
    }
    var names: [String] = []
    for block in blocks[start...] where block.kind == .variable {
        let name = block.variableName.trimmingCharacters(in: .whitespacesAndNewlines)
        if ShellSession.isValidVariableName(name) {
            names.append(name)
        }
    }
    return names
}

/// 有沒有在目前的 shell 執行 script（source 或 .，第 23 章）：有的話結束時要記住 script 改變的變數
func pipelineSources(_ blocks: [Block]) -> Bool {
    blocks.contains { $0.kind == .runScript && ($0.scriptMode == .source || $0.scriptMode == .dot) }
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

/// 這一行有沒有「會改動檔案，而且路徑用萬用字元」的拼塊
func pipelineNeedsMatches(_ blocks: [Block]) -> Bool {
    blocks.contains { $0.findChangesFiles || ($0.kind.isWrite && $0.expandWildcards && $0.hasWildcardPath) }
}

/// 確認之前要列出的路徑；一行有多個指令時是 nil（前面的指令可能會切換目錄或改動檔案，先列出的結果不準）
func pipelineMatchPaths(_ blocks: [Block]) -> [String]? {
    guard pipelineNeedsMatches(blocks), !pipelineIsLine(blocks) else { return nil }
    if blocks.first?.findChangesFiles == true { return nil }
    return blocks.first?.cleanedPaths
}

/// 「尋找檔案」要改動檔案時，確認之前先列出檔案的指令；一行有多個指令時是 nil
func pipelineFindListCommand(_ blocks: [Block]) -> String? {
    guard !pipelineIsLine(blocks) else { return nil }
    return blocks.first?.findListCommand
}

func matchedFilesSummary(_ files: [String]) -> String {
    if files.isEmpty {
        return "沒有符合的檔案。"
    }
    var lines = ["符合的檔案（\(files.count) 個）："]
    for file in files.prefix(10) {
        lines.append(file.replacingOccurrences(of: "\n", with: "⏎"))
    }
    if files.count > 10 {
        lines.append("…還有 \(files.count - 10) 個")
    }
    if files.contains(where: { $0.hasPrefix("-") }) {
        lines.append("注意：有檔名以 - 開頭，會被當成選項。")
    }
    return lines.joined(separator: "\n")
}

private func replaceFirstOccurrence(_ s: String?, old: String, new: String) -> String? {
    guard let s, let range = s.range(of: old) else { return nil }
    return s.replacingCharacters(in: range, with: new)
}

/// 重複執行的取代（!l:s/1/3）：依序看每一個拼塊，每個拼塊依序看這些文字欄位：
/// paths 的每一個、path、text、replacement、source。
/// 第一個包含 old 的欄位，把其中第一個 old 換成 new，其他都不變；都沒有包含時是 nil。回傳的拼塊都用 copied()
func blocksSubstituting(_ blocks: [Block], _ old: String, _ new: String) -> [Block]? {
    guard !old.isEmpty else { return nil }
    var result = blocks.map { $0.copied() }
    for i in result.indices {
        for j in result[i].paths.indices {
            if let r = replaceFirstOccurrence(result[i].paths[j], old: old, new: new) {
                result[i].paths[j] = r
                return result
            }
        }
        if let r = replaceFirstOccurrence(result[i].path, old: old, new: new) {
            result[i].path = r
            return result
        }
        if let r = replaceFirstOccurrence(result[i].text, old: old, new: new) {
            result[i].text = r
            return result
        }
        if let r = replaceFirstOccurrence(result[i].replacement, old: old, new: new) {
            result[i].replacement = r
            return result
        }
        if let r = replaceFirstOccurrence(result[i].source, old: old, new: new) {
            result[i].source = r
            return result
        }
    }
    return nil
}
```

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。