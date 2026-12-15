上一步新增了 4 種拼塊（`splitArguments`、`commandType`、`alias`、`traceExpansion`）、`isSession`、`CommandTypeMode`、`AliasMode`，以及 `DirectoryAction` 的 3 個新 case。這一步加上**欄位、工作階段操作與管線規則**。**只修改這 2 個檔案**：`Block.swift`、`Pipeline.swift`。其他檔案都不要動，也不要輸出。

原本的欄位、函式與規則一律**保持原樣**，只加新的東西或照下面改。

## 可以使用的 API（已完成，不要修改）
```swift
// VisualTerminalCore
ShellSession.isValidAliasName(_ name: String) -> Bool   // 英文字母、數字、_ . + -，不以 - 開頭
struct ShellAlias { init(name: String, value: String); var definition: String }   // definition 是 "alias city='echo Antwerp'"
// BlockKind.swift
kind.isSession: Bool    // alias、traceExpansion
```

## 一、Block.swift

### 1. 新增 9 個欄位（加在 `var keepOpen = true` 那一行的下一行，依這個順序）
```swift
var noNewline = false              // 輸入文字：不換行（echo -n）
var interpretEscapes = false       // 輸入文字：解讀 \t \n（echo -e）
var useBinEcho = false             // 輸入文字：用 /bin/echo 程式，不用 shell 內建的 echo
var interactive = false            // 刪除：逐一詢問（rm -i）
var commandTypeMode: CommandTypeMode = .type   // 指令類型；指令名稱用原本的 paths
var aliasMode: AliasMode = .list
var aliasName = ""
var aliasValue = ""
var traceOn = true                 // 顯示展開：true 是 set -x、false 是 set +x
```
（「拆解參數」用原本的 `text` 欄位，不用新增。）`init(kind:)` 不用改。

### 2. `directoryAction`：在 `default: return nil` 的前面加 2 個分支
```swift
case .alias:
    let name = aliasName.trimmingCharacters(in: .whitespaces)
    switch aliasMode {
    case .define:
        guard ShellSession.isValidAliasName(name),
              !aliasValue.trimmingCharacters(in: .whitespaces).isEmpty,
              !aliasValue.contains("\n") else { return nil }
        return .alias(name, aliasValue)
    case .remove:
        guard ShellSession.isValidAliasName(name) else { return nil }
        return .unalias(name)
    case .list, .query, .run:
        return nil
    }
case .traceExpansion:
    return .trace(traceOn)
```
注意：`aliasValue` 不要去掉前後空白（照使用者輸入的內容）。

### 3. `displayCommand`：在 `default: return command` 的前面加 2 個分支
```swift
case .alias:
    switch directoryAction {
    case .alias(let name, let value): return ShellAlias(name: name, value: value).definition
    case .unalias(let name): return "unalias " + name
    default: return command
    }
case .traceExpansion:
    return traceOn ? "set -x" : "set +x"
```

## 二、Pipeline.swift

### 1. `pipelineCommand`：工作階段拼塊只能單獨使用
在第二行 `if blocks.contains(where: { $0.kind.isTerminal }) && blocks.count != 1 { return nil }` 的下一行加：
```swift
if blocks.contains(where: { $0.kind.isSession }) && blocks.count != 1 { return nil }
```

### 2. `pipelineAction` 改成
```swift
func pipelineAction(_ blocks: [Block]) -> DirectoryAction? {
    guard blocks.count == 1 else { return nil }
    return blocks[0].directoryAction
}
```
（只有目錄、別名的建立與移除、顯示展開會有 `directoryAction`，其他拼塊是 nil，所以結果和原本一樣，只是多了新的操作。）

### 3. 新增函式（放在 `pipelineIsTerminal` 的下面）
```swift
/// 執行時保持鍵盤輸入開啟，讓使用者回答詢問：
/// 刪除（rm -i，或 rm 的別名是 rm -i）、執行別名（別名的內容可能會詢問）
func pipelineAcceptsInput(_ blocks: [Block]) -> Bool {
    blocks.contains { $0.kind == .remove || ($0.kind == .alias && $0.aliasMode == .run) }
}
```

`pipelineIsWrite`、`pipelineIsTerminal`、`pipelineDisplay`、`escapeFind`、`escapeReplacement` 都不要改。

請輸出 2 個完整檔案，每個檔案前一行寫 `// File: 檔名.swift`。

【目前專案的檔案】
```swift
// File: Block.swift
// File: Block.swift
// 一個拼塊：種類與參數；畫面顯示用的指令與目錄操作（組裝 shell 指令在 BlockCommand.swift）
import Foundation
import VisualTerminalCore

struct Block: Identifiable, Equatable, Sendable {
    let id: UUID
    var kind: BlockKind
    var includeStopped = true
    var columns: [ContainerColumn] = [.name, .status]
    var container = ""
    var path = ""
    var text = ""
    var replacement = ""
    var ignoreCase = true
    var invert = false
    var useRegex = false
    var count = 10
    var reverse = false
    var numeric = false
    var paths: [String] = [""]
    var showAll = false
    var longFormat = false
    var humanSizes = false
    var target: DirectoryTargetKind = .path
    var createParents = false
    var stackAction: StackAction = .push
    var topic = ""
    var manualMode: ManualMode = .full
    var section = 0
    var readMode: ReadMode = .all
    var listSort: ListSort = .name
    var append = false
    var url = ""
    var setTime = false
    var time: Date = Date().addingTimeInterval(-86_400)
    var recursive = false
    var force = false
    var onlyAtEnd = true
    var source = ""                    // 複製位元組的來源（dd 的 if=）；目的地用原本的 path
    var blockSize = 512                // 複製位元組的區塊大小（bs=）；次數用原本的 count
    var byteFormat: ByteFormat = .octal
    var keepOpen = true                // 終端機裝置：顯示之後保持開啟，接收其他分頁送來的文字

    init(kind: BlockKind) {
        self.id = UUID()
        self.kind = kind
        if kind == .containerLogs {
            self.count = 100
        }
        if kind == .copyBytes {
            self.count = 1
        }
    }

    var cleanedPaths: [String] {
        paths
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    var heredocTrailer: String? {
        guard kind == .text else { return nil }
        let trimmed = text.trimmingCharacters(in: .newlines)
        guard !trimmed.isEmpty, trimmed.contains("\n") else { return nil }
        return ShellQuote.heredoc(trimmed).trailer
    }

    var directoryAction: DirectoryAction? {
        switch kind {
        case .changeDirectory:
            switch target {
            case .home: return .cd(.home)
            case .parent: return .cd(.parent)
            case .root: return .cd(.root)
            case .previous: return .cd(.previous)
            case .path:
                let p = path.trimmingCharacters(in: .whitespaces)
                return p.isEmpty ? nil : .cd(.path(p))
            }
        case .directoryStack:
            switch stackAction {
            case .push:
                let p = path.trimmingCharacters(in: .whitespaces)
                return p.isEmpty ? nil : .pushd(p)
            case .pop:
                return .popd
            }
        default:
            return nil
        }
    }

    var displayCommand: String? {
        switch kind {
        case .changeDirectory:
            switch target {
            case .home: return "cd"
            case .parent: return "cd .."
            case .root: return "cd /"
            case .previous: return "cd -"
            case .path:
                let p = path.trimmingCharacters(in: .whitespaces)
                return p.isEmpty ? nil : "cd " + ShellQuote.path(p)
            }
        case .directoryStack:
            switch stackAction {
            case .push:
                let p = path.trimmingCharacters(in: .whitespaces)
                return p.isEmpty ? nil : "pushd " + ShellQuote.path(p)
            case .pop:
                return "popd"
            }
        default:
            return command
        }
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

func pipelineCommand(_ blocks: [Block]) -> String? {
    guard !blocks.isEmpty else { return nil }
    if blocks.contains(where: { $0.kind.isTerminal }) && blocks.count != 1 { return nil }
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
    if let first = body.first, let trailer = first.heredocTrailer {
        result += trailer
    }
    return result
}

func pipelineIsWrite(_ blocks: [Block]) -> Bool {
    guard let first = blocks.first else { return false }
    if first.kind.isWrite { return true }
    if let last = blocks.last, last.kind.isSink { return true }
    return false
}

/// 整條管線是「終端機裝置」：要用終端機裝置（pty）執行
func pipelineIsTerminal(_ blocks: [Block]) -> Bool {
    blocks.count == 1 && blocks[0].kind.isTerminal
}

func pipelineAction(_ blocks: [Block]) -> DirectoryAction? {
    guard blocks.count == 1, blocks[0].kind.isNavigation else { return nil }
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