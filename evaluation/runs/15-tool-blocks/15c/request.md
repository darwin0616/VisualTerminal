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

【目前專案的檔案】
```swift
// File: BlockCard.swift
// File: BlockCard.swift
// 管線中的一張拼塊卡片：標題列（名稱、寫入標籤、上移下移、刪除）與欄位綁定用的小工具；各拼塊的參數畫面在 BlockControls.swift
import SwiftUI

struct BlockCard: View {
    let block: Block
    let index: Int
    let model: WorkspaceModel

    func setField<T>(_ keyPath: WritableKeyPath<Block, T>, _ value: T) {
        guard let i = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[i][keyPath: keyPath] = value
    }

    func binding<T>(_ keyPath: WritableKeyPath<Block, T>) -> Binding<T> {
        Binding(
            get: { model.blocks.first(where: { $0.id == block.id })?[keyPath: keyPath] ?? block[keyPath: keyPath] },
            set: { setField(keyPath, $0) }
        )
    }

    func setColumns(_ cols: [ContainerColumn]) {
        guard let i = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[i].columns = cols
    }

    func pathsBinding(_ i: Int) -> Binding<String> {
        Binding(
            get: {
                guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }),
                      i < model.blocks[bi].paths.count else { return block.paths[safe: i] ?? "" }
                return model.blocks[bi].paths[i]
            },
            set: { newValue in
                guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }),
                      i < model.blocks[bi].paths.count else { return }
                model.blocks[bi].paths[i] = newValue
            }
        )
    }

    func removePath(_ i: Int) {
        guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        guard model.blocks[bi].paths.count > 1, i < model.blocks[bi].paths.count else { return }
        model.blocks[bi].paths.remove(at: i)
    }

    func addPath() {
        guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[bi].paths.append("")
    }

    func intFieldBinding(_ keyPath: WritableKeyPath<Block, Int>, range: ClosedRange<Int>) -> Binding<String> {
        Binding(
            get: {
                let current = model.blocks.first(where: { $0.id == block.id })?[keyPath: keyPath] ?? block[keyPath: keyPath]
                return String(current)
            },
            set: { newValue in
                let digits = newValue.filter(\.isNumber)
                guard let n = Int(digits) else { return }
                setField(keyPath, min(max(n, range.lowerBound), range.upperBound))
            }
        )
    }

    @ViewBuilder
    func pathList(_ placeholder: String, addTitle: String = "加入路徑") -> some View {
        ForEach(Array(block.paths.enumerated()), id: \.offset) { i, _ in
            HStack {
                TextField(placeholder, text: pathsBinding(i))
                    .textFieldStyle(.roundedBorder)
                Button {
                    removePath(i)
                } label: {
                    Image(systemName: "minus.circle")
                }
                .disabled(block.paths.count <= 1)
                .help("刪除這一列")
            }
        }
        Button {
            addPath()
        } label: {
            Label(addTitle, systemImage: "plus.circle")
        }
        .buttonStyle(.borderless)
        if block.hasWildcardPath {
            Toggle("展開萬用字元（* 任意文字、? 一個字元、[0-9] 其中一個字元）", isOn: binding(\.expandWildcards))
            if !block.expandWildcards {
                Text("不展開：* ? [ ] 當成檔名裡的一般字元。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: block.kind.symbol)
                Text(block.kind.title)
                    .font(.headline)
                if block.kind.writesFile {
                    if block.kind == .remove {
                        Text("刪除")
                            .font(.caption2)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(.red.opacity(0.3), in: Capsule())
                    } else {
                        Text("寫入")
                            .font(.caption2)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(.yellow.opacity(0.3), in: Capsule())
                    }
                }
                Spacer()
                if block.kind.category == .filter {
                    Button { model.move(block.id, up: true) } label: {
                        Image(systemName: "chevron.up")
                    }
                    .disabled(!model.canMove(block.id, up: true))
                    .help("上移")
                    Button { model.move(block.id, up: false) } label: {
                        Image(systemName: "chevron.down")
                    }
                    .disabled(!model.canMove(block.id, up: false))
                    .help("下移")
                }
                Button(role: .destructive) { model.remove(block.id) } label: {
                    Image(systemName: "trash")
                }
                .help("刪除")
            }

            controls
        }
        .padding(10)
        .background(
            block.kind.isConnector || block.kind == .background
                ? Color.accentColor.opacity(0.15)
                : Color(nsColor: .textBackgroundColor)
        )
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
```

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
            guard i > 0, blocks[i - 1].kind.acceptsErrorOutput, let text = block.command else { return nil }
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
    blocks.contains { $0.kind == .remove }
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
        if first.kind.isWrite { return true }
        if let last = segment.blocks.last, last.kind.isSink { return true }
        if segment.blocks.contains(where: { $0.kind == .errorOutput && $0.errorMode == .file }) { return true }
        if segment.blocks.contains(where: { $0.kind == .tee }) { return true }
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
    blocks.contains { $0.kind.isWrite && $0.expandWildcards && $0.hasWildcardPath }
}

/// 確認之前要列出的路徑；一行有多個指令時是 nil（前面的指令可能會切換目錄或改動檔案，先列出的結果不準）
func pipelineMatchPaths(_ blocks: [Block]) -> [String]? {
    guard pipelineNeedsMatches(blocks), !pipelineIsLine(blocks) else { return nil }
    return blocks.first?.cleanedPaths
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
```

```swift
// File: WorkspaceModel.swift
// File: WorkspaceModel.swift
import Foundation
import VisualTerminalCore

struct LogEntry: Identifiable {
    let id: UUID
    let command: String
    let startedAt: Date
    var directory = ""
    var output: String = ""
    var exitCode: Int32?
    var stopped = false
    var running = true
    var background = false
    var prompt: String?      // 設定過 PS1 時的提示字元；nil 時顯示「目錄 $」
    var blocks: [Block] = []   // 執行當時的拼塊，可以放回拼塊區

    init(command: String) {
        self.id = UUID()
        self.command = command
        self.startedAt = Date()
    }

    init(command: String, directory: String) {
        self.id = UUID()
        self.command = command
        self.startedAt = Date()
        self.directory = directory
    }
}

@MainActor
@Observable
final class WorkspaceModel {
    let id = UUID()
    var title = "終端機 1"

    private let connection: any CommandRunner
    var blocks: [Block] = [Block(kind: .containerList)]
    var containers: [String] = []
    var log: [LogEntry] = []
    var isRunning = false
    private(set) var shell: ShellSession?
    var startError: String?
    var pendingConfirmation: String?
    private(set) var pendingDetails: String?   // 確認畫面要顯示的「符合的檔案」
    private(set) var isPreparing = false       // 正在查詢符合的檔案，還沒跳出確認
    var cwdDisplay: String = "~"
    var aliases: [ShellAlias] = []
    var trace = false
    var nounset = false
    var noclobber = false
    private(set) var history = CommandHistory<[Block]>()
    var variables: [ShellVariable] = []
    var acceptsInput = false
    private var inputContinuation: AsyncStream<String>.Continuation?

    private var runTask: Task<Void, Never>?
    private var backgroundTasks: [UUID: Task<Void, Never>] = [:]

    init(connection: any CommandRunner) {
        self.connection = connection
    }

    var command: String? {
        pipelineDisplay(blocks)
    }

    var canRun: Bool {
        shell != nil
            && !isRunning
            && !isPreparing
            && (pipelineAction(blocks) != nil || pipelineCommand(blocks) != nil)
    }

    var pendingIsDestructive: Bool {
        pendingConfirmation != nil && pipelineIsDestructive(blocks)
    }

    var hasBackground: Bool {
        log.contains { $0.running && $0.background }
    }

    func start() async {
        do {
            shell = try await ShellSession.start(connection)
            startError = nil
            cwdDisplay = shell?.displayCwd ?? "~"
        } catch {
            shell = nil
            startError = error.localizedDescription
            cwdDisplay = "~"
        }
        await loadContainers()
    }

    func add(_ kind: BlockKind) {
        let block = Block(kind: kind)

        if kind.isConnector {
            if blocks.isEmpty { return }
            if blocks.last?.kind == .background { return }
            if blocks.contains(where: { $0.kind.isAlone }) { return }
            // 【Claude 修正】10d 沒有限定「內嵌」，連 ; && || 也不能接在子 shell 後面
            if kind == .embed, blocks.contains(where: { $0.kind == .childShell }) { return }
            if blocks.last?.kind.isConnector == true {
                blocks[blocks.count - 1] = block
            } else {
                blocks.append(block)
            }
            return
        }

        if kind == .background {
            if blocks.isEmpty { return }
            if blocks.last?.kind.isConnector == true || blocks.last?.kind == .background { return }
            if blocks.contains(where: { $0.kind.isAlone || $0.kind == .alias || $0.kind == .variable || $0.kind == .childShell }) { return }
            blocks.append(block)
            return
        }

        // 錯誤訊息：接在目前這一段最後一個指令後面（存到檔案的前面）；那裡已經有一塊時換掉
        if kind == .errorOutput {
            let active = activeSegmentRange(blocks)
            var index = active.upperBound
            if index > active.lowerBound, blocks[index - 1].kind.isSink { index -= 1 }
            guard index > active.lowerBound else { return }
            if blocks[index - 1].kind == .errorOutput {
                blocks[index - 1] = block
            } else if blocks[index - 1].kind.acceptsErrorOutput {
                blocks.insert(block, at: index)
            }
            return
        }

        let range = activeSegmentRange(blocks)
        let before = Array(blocks[..<range.lowerBound])
        let after = Array(blocks[range.upperBound...])

        if before.last?.kind == .embed {
            if kind.acceptsEmbedded || kind.category == .filter || kind.isSink {
                // 允許加入
            } else {
                return
            }
        }

        if !before.isEmpty && kind.isAlone {
            return
        }
        if kind.isAlone || kind == .alias || kind == .variable || kind == .childShell {
            let newAfter: [Block] = []
            blocks = before + adding(block, to: Array(blocks[range])) + newAfter
            return
        }
        // 換掉的資料來源不能接「錯誤訊息」時，把它一起拿掉
        blocks = pipelineNormalized(before + adding(block, to: Array(blocks[range])) + after)
    }

    /// 把一塊加進一段（一條管線）裡，回傳新的一段
    private func adding(_ block: Block, to segment: [Block]) -> [Block] {
        let kind = block.kind

        if kind.isSink {
            // 存到檔案：只能放在最後
            if segment.isEmpty { return segment }
            if let first = segment.first, first.kind.isNavigation || first.kind.isWrite || first.kind.isTerminal || first.kind.isSession {
                return segment
            }
            if segment.last?.kind.isSink == true {
                var newSegment = segment
                newSegment[newSegment.count - 1] = block
                return newSegment
            } else {
                var newSegment = segment
                newSegment.append(block)
                return newSegment
            }
        }

        if kind.isNavigation || kind.isWrite || kind.isTerminal || kind.isSession {
            return [block]
        }

        if kind.isSource {
            if let first = segment.first, first.kind.isNavigation || first.kind.isWrite || first.kind.isTerminal || first.kind.isSession {
                return [block]
            } else if segment.first?.kind.isSource == true {
                // 只換第一塊，保留後面的過濾
                var newSegment = segment
                newSegment[0] = block
                return newSegment
            } else {
                var newSegment = segment
                newSegment.insert(block, at: 0)
                return newSegment
            }
        }

        // 過濾拼塊
        if let first = segment.first, first.kind.isNavigation || first.kind.isWrite || first.kind.isTerminal || first.kind.isSession {
            return segment
        }
        if segment.last?.kind.isSink == true {
            var newSegment = segment
            newSegment.insert(block, at: newSegment.count - 1)
            return newSegment
        } else {
            var newSegment = segment
            newSegment.append(block)
            return newSegment
        }
    }

    func remove(_ id: UUID) {
        blocks.removeAll { $0.id == id }
        blocks = pipelineNormalized(blocks)
    }

    /// 這一塊能不能往上／往下移：只有過濾拼塊可以，而且只能在自己的那一段裡，不能移到第一塊（資料來源）或存到檔案的位置
    func canMove(_ id: UUID, up: Bool) -> Bool {
        guard let index = blocks.firstIndex(where: { $0.id == id }) else { return false }
        guard blocks[index].kind.category == .filter else { return false }
        let target = up ? index - 1 : index + 1
        guard target >= 0, target < blocks.count else { return false }
        guard blocks[target].kind.category == .filter else { return false }
        return true
    }

    func move(_ id: UUID, up: Bool) {
        guard canMove(id, up: up) else { return }
        guard let index = blocks.firstIndex(where: { $0.id == id }) else { return }
        let target = up ? index - 1 : index + 1
        blocks.swapAt(index, target)
    }

    func clearBlocks() {
        blocks = []
    }

    func loadContainers() async {
        do {
            let (out, _, _) = try await connection.runCollecting("docker ps -a --format '{{.Names}}'")
            containers = out.split(separator: "\n").map { String($0) }.filter { !$0.isEmpty }
        } catch {
            containers = []
        }
    }

    func run() {
        guard canRun else { return }

        if case .again(let event)? = pipelineAction(blocks) {
            repeatCommand(event)
            return
        }

        if let action = pipelineAction(blocks) {
            let display = pipelineDisplay(blocks) ?? ""
            let entry = LogEntry(command: display, directory: cwdDisplay)
            log.append(entry)
            let entryID = entry.id
            loadPrompt(for: entryID)
            remember(display, entryID: entryID)
            isRunning = true
            runTask = Task { [weak self] in
                guard let self else { return }
                await self.executeDirectoryAction(action, entryID: entryID)
            }
            return
        }

        if pipelineIsWrite(blocks) {
            if let cmd = pipelineCommand(blocks) {
                askConfirmation(cmd)
            }
            return
        }

        execute()
    }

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

    func confirmRun() {
        guard let _ = pendingConfirmation else { return }
        pendingConfirmation = nil
        pendingDetails = nil
        guard !isRunning else { return }
        execute()
    }

    private func execute() {
        guard let runCommand = pipelineRunCommand(blocks), let display = pipelineCommand(blocks) else { return }
        if pipelineRunsInBackground(blocks) {
            executeInBackground(runCommand, display: display)
        } else {
            executeShellCommand(runCommand, directory: cwdDisplay, terminal: pipelineIsTerminal(blocks), line: pipelineIsLine(blocks), input: pipelineAcceptsInput(blocks), variables: pipelineVariableNames(blocks))
        }
    }

    func cancelConfirmation() {
        pendingConfirmation = nil
        pendingDetails = nil
    }

    func stop() {
        endInput()
        runTask?.cancel()
        runTask = nil
        if let idx = log.lastIndex(where: { $0.running && !$0.background }) {
            log[idx].stopped = true
            log[idx].running = false
        }
        isRunning = false
    }

    func stopBackground(_ id: UUID) {
        guard let idx = log.firstIndex(where: { $0.id == id }) else { return }
        guard log[idx].running, log[idx].background else { return }
        backgroundTasks[id]?.cancel()
        backgroundTasks.removeValue(forKey: id)
        log[idx].stopped = true
        log[idx].running = false
    }

    /// 全部停止（關閉分頁、中斷連線時）：執行中的指令與所有背景的指令
    func stopAll() {
        if isRunning {
            stop()
        }
        for entry in log where entry.running && entry.background {
            stopBackground(entry.id)
        }
    }

    func clearLog() {
        log.removeAll { !$0.running }
    }

    /// 把一行回答送給執行中的指令（後面自動加換行），並記在輸出紀錄（和終端機一樣會顯示打的字）
    func sendInput(_ text: String) {
        guard acceptsInput, let continuation = inputContinuation else { return }
        continuation.yield(text + "\n")
        if let idx = log.lastIndex(where: { $0.running && !$0.background }) {
            appendOutput(text + "\n", to: log[idx].id)
        }
    }

    /// 結束鍵盤輸入（像按 Ctrl-D）
    func endInput() {
        inputContinuation?.finish()
        inputContinuation = nil
        acceptsInput = false
    }

    private func executeDirectoryAction(_ action: DirectoryAction, entryID: UUID) async {
        guard let shell else {
            setOutput("尚未連線到工作階段\n", exitCode: 1, to: entryID)
            finish(entryID)
            return
        }
        do {
            switch action {
            case .cd(let target):
                let newPath = try await shell.changeDirectory(target)
                setOutput("目前位置：" + shell.display(newPath) + "\n", exitCode: 0, to: entryID)
            case .pushd(let path):
                let stack = try await shell.pushDirectory(path)
                setOutput(stack.map { shell.display($0) }.joined(separator: " ") + "\n", exitCode: 0, to: entryID)
            case .popd:
                let stack = try await shell.popDirectory()
                setOutput(stack.map { shell.display($0) }.joined(separator: " ") + "\n", exitCode: 0, to: entryID)
            case .alias(let name, let value):
                let r = try await shell.defineAlias(name, value)
                setOutput(r.stdout + r.stderr, exitCode: r.exitCode ?? 1, to: entryID)
            case .unalias(let name):
                let r = try await shell.removeAlias(name)
                setOutput(r.stdout + r.stderr, exitCode: r.exitCode ?? 1, to: entryID)
            case .trace(let on):
                shell.setTrace(on)
                setOutput(on ? "之後的指令會先顯示展開後的結果（+ 開頭的行）\n" : "不再顯示展開的結果\n", exitCode: 0, to: entryID)
            case .nounset(let on):
                shell.setNounset(on)
                setOutput(on ? "之後使用不存在的變數時會顯示錯誤（unbound variable）\n" : "不存在的變數會代入空白\n", exitCode: 0, to: entryID)
            case .noclobber(let on):
                shell.setNoclobber(on)
                setOutput(on ? "之後存到已經存在的檔案時會顯示錯誤，不會覆蓋\n" : "存到已經存在的檔案時會直接覆蓋\n", exitCode: 0, to: entryID)
            case .history(let count):
                setOutput(history.listing(count), exitCode: 0, to: entryID)
            case .again:
                break
            }
        } catch {
            setOutput(error.localizedDescription + "\n", exitCode: 1, to: entryID)
        }
        cwdDisplay = shell.displayCwd
        aliases = shell.aliases
        trace = shell.trace
        nounset = shell.nounset
        noclobber = shell.noclobber
        finish(entryID)
    }

    private func executeShellCommand(_ cmd: String, directory: String, terminal: Bool = false, line: Bool = false, input: Bool = false, variables names: [String] = []) {
        guard let shell else { return }
        let entry = LogEntry(command: cmd, directory: directory)
        log.append(entry)
        let entryID = entry.id
        loadPrompt(for: entryID)
        remember(cmd, entryID: entryID)
        isRunning = true

        let events: AsyncThrowingStream<SSHOutput, Error>
        if line || !names.isEmpty {
            if input {
                let (stream, continuation) = AsyncStream.makeStream(of: String.self)
                inputContinuation = continuation
                acceptsInput = true
                events = shell.runLine(cmd, input: stream, variables: names)
            } else {
                events = shell.runLine(cmd, variables: names)
            }
        } else if terminal {
            events = shell.runInTerminal(cmd)
        } else if input {
            let (stream, continuation) = AsyncStream.makeStream(of: String.self)
            inputContinuation = continuation
            acceptsInput = true
            events = shell.run(cmd, input: stream)
        } else {
            events = shell.run(cmd)
        }

        runTask = Task { [weak self] in
            guard let self else { return }
            await self.consume(events, entryID: entryID)
            if !Task.isCancelled, let shell = self.shell {
                self.cwdDisplay = shell.displayCwd
                self.variables = shell.variables
                let size = self.variables.first { $0.name == "HISTSIZE" }.flatMap { Int($0.value) } ?? 1000
                self.history.limit = size < 0 ? Int.max : size
            }
            self.finish(entryID)
        }
    }

    /// 在背景執行：不影響 isRunning，可以馬上執行別的指令
    private func executeInBackground(_ cmd: String, display: String) {
        guard let shell else { return }
        var entry = LogEntry(command: display, directory: cwdDisplay)
        entry.background = true
        log.append(entry)
        let entryID = entry.id
        loadPrompt(for: entryID)
        remember(display, entryID: entryID)

        let events = shell.run(cmd)
        backgroundTasks[entryID] = Task { [weak self] in
            guard let self else { return }
            await self.consume(events, entryID: entryID)
            if let idx = self.log.firstIndex(where: { $0.id == entryID }) {
                self.log[idx].running = false
            }
            self.backgroundTasks.removeValue(forKey: entryID)
        }
    }

    private func consume(_ events: AsyncThrowingStream<SSHOutput, Error>, entryID: UUID) async {
        do {
            for try await event in events {
                if Task.isCancelled { break }
                switch event {
                case .stdout(let text), .stderr(let text):
                    appendOutput(text, to: entryID)
                case .exit(let code):
                    setExitCode(code, for: entryID)
                }
            }
        } catch {
            if !Task.isCancelled {
                appendOutput("\n執行失敗：" + error.localizedDescription, to: entryID)
            }
        }
    }

    private func setOutput(_ text: String, exitCode: Int32, to id: UUID) {
        guard let idx = log.firstIndex(where: { $0.id == id }) else { return }
        log[idx].output = text
        log[idx].exitCode = exitCode
    }

    /// 記住執行的指令與當時的拼塊（歷史紀錄、放回拼塊）。要在執行之前呼叫，history 才會列出自己
    private func remember(_ command: String, entryID: UUID) {
        history.add(command, item: blocks)
        if let idx = log.firstIndex(where: { $0.id == entryID }) {
            log[idx].blocks = blocks
        }
    }

    /// 設定過 PS1 時，取得這一筆紀錄的提示字元。要在執行指令之前呼叫（用執行前的位置）
    private func loadPrompt(for id: UUID) {
        guard let request = shell?.promptRequest() else { return }
        Task { [weak self] in
            guard let text = await request() else { return }
            guard let self, let idx = self.log.firstIndex(where: { $0.id == id }) else { return }
            self.log[idx].prompt = text
        }
    }

    private func appendOutput(_ text: String, to id: UUID) {
        guard let idx = log.firstIndex(where: { $0.id == id }) else { return }
        let current = log[idx].output
        if current.count >= 200_000 {
            if !current.hasSuffix("…（輸出過長，已截斷）") {
                log[idx].output = current + "…（輸出過長，已截斷）"
            }
            return
        }
        log[idx].output += text
        if log[idx].output.count > 200_000 {
            log[idx].output = String(log[idx].output.prefix(200_000)) + "…（輸出過長，已截斷）"
        }
    }

    private func setExitCode(_ code: Int32, for id: UUID) {
        guard let idx = log.firstIndex(where: { $0.id == id }) else { return }
        log[idx].exitCode = code
    }

    private func finish(_ id: UUID) {
        guard let idx = log.firstIndex(where: { $0.id == id }) else { return }
        guard log[idx].running else { return }
        endInput()
        log[idx].running = false
        isRunning = false
        runTask = nil
    }
}
```

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。