上一步你新增了 3 種拼塊的宣告（`copyBytes`、`byteDump`、`terminalDevice`），驗收通過。這一步替它們**組出指令**。**只修改 `BlockCommand.swift` 與 `Pipeline.swift`**，其他檔案都不要動，也不要輸出。原本的程式碼一律保持原樣，只加新的東西。

驗收標準是 Linux 課本 *Linux Fundamentals* 第 11 章（14 題）的練習，我會用程式**逐字比對**你組出的指令。

## 可以使用的 API（已完成，不要修改、不要自己實作）
```swift
// 模組 VisualTerminalCore
ShellQuote.quote("a b")              // → 'a b'（只含安全字元時不加引號）
ShellQuote.glob("/dev/sd*")          // → /dev/sd*（* ? 不加引號，其他和 path 相同）
ShellQuote.operand("if", "/dev/zero")  // → if=/dev/zero
ShellQuote.operand("of", "~/a b.txt")  // → of="$HOME"/'a b.txt'（= 後面的 ~ 不是每個 shell 都會展開，所以寫成 "$HOME"）

// Block.swift（上一步完成）
block.source: String        // 複製位元組的來源
block.path: String          // 複製位元組的目的地
block.count: Int            // 複製位元組的次數（copyBytes 預設 1）
block.blockSize: Int        // 複製位元組的區塊大小（預設 512）
block.byteFormat: ByteFormat   // .octal .character .hex
block.keepOpen: Bool        // 終端機裝置：保持開啟（預設 true）
block.cleanedPaths: [String]   // paths 去掉頭尾空白與空字串
kind.isTerminal: Bool       // 只有 terminalDevice 是 true
```

## 一、BlockCommand.swift
在 `var command` 的 `switch kind` 裡，**拿掉最後的**
```swift
        // 【Claude 準備】06a 先新增拼塊種類、06b 才寫指令：暫時讓新種類回傳 nil，06b 會拿掉這兩行
        default:
            return nil
```
換成下面 3 個 case：

### copyBytes（複製位元組，dd）
1. `src` = `source` 去掉頭尾空白；`dst` = `path` 去掉頭尾空白。
2. 下列任一情況回傳 `nil`：`src` 是空的、`dst` 是空的、`count < 1`、`blockSize < 1`、`dst` 以 `"/dev/"` 開頭（新手工具不寫入裝置）。
3. 回傳 `"dd " + ShellQuote.operand("if", src) + " " + ShellQuote.operand("of", dst) + " count=\(count) bs=\(blockSize)"`

| 欄位 | 指令 |
|---|---|
| source `/dev/zero`、path `zeroes.txt`、count 1、blockSize 100 | `dd if=/dev/zero of=zeroes.txt count=1 bs=100` |
| source `~/a b`、path `~/c` | `dd if="$HOME"/'a b' of="$HOME"/c count=1 bs=512` |
| path `/dev/sda` | `nil` |

### byteDump（位元組內容，od）
1. `cleaned = cleanedPaths`；空的回傳 `nil`。
2. `cmd = "od"`；`byteFormat` 是 `.character` 時加 `" -c"`，`.hex` 時加 `" -t x1"`，`.octal` 不加。
3. 有任何路徑以 `"-"` 開頭時加 `" --"`。
4. 加上 `" " + cleaned.map { ShellQuote.glob($0) }.joined(separator: " ")`。

| 欄位 | 指令 |
|---|---|
| paths `["zeroes.txt"]` | `od zeroes.txt` |
| paths `["a", "b c"]`、`.character` | `od -c a 'b c'` |
| paths `["-x"]`、`.hex` | `od -t x1 -- -x` |

### terminalDevice（終端機裝置）
回傳 `"tty; who am i"`；`keepOpen` 是 true 時後面再加 `"; sleep infinity"`。

| keepOpen | 指令 |
|---|---|
| true | `tty; who am i; sleep infinity` |
| false | `tty; who am i` |

## 二、Pipeline.swift
1. `pipelineCommand`：在函式**最前面**（`guard !blocks.isEmpty` 的下一行）加上：只要有任何一塊 `kind.isTerminal`，而且 `blocks.count != 1`，就回傳 `nil`（終端機裝置只能單獨使用，不能接過濾或存到檔案）。其他規則不變。
2. 在 `pipelineIsWrite` 的下面新增：
```swift
/// 整條管線是「終端機裝置」：要用終端機裝置（pty）執行
func pipelineIsTerminal(_ blocks: [Block]) -> Bool {
    blocks.count == 1 && blocks[0].kind.isTerminal
}
```
3. `escapeFind`、`escapeReplacement`、`pipelineIsWrite`、`pipelineAction`、`pipelineDisplay` 都不要改。

請輸出 2 個完整檔案，每個檔案前一行寫 `// File: 檔名.swift`。

【目前專案的檔案】
```swift
// File: BlockCommand.swift
// 每種拼塊組出的 shell 指令（逐字規定，見 steps/ 的規格與 vt-*-blocks 驗收）
import Foundation
import VisualTerminalCore

extension Block {
    var command: String? {
        switch kind {
        case .containerList:
            guard !columns.isEmpty else { return nil }
            let ordered = ContainerColumn.allCases.filter { columns.contains($0) }
            let format = ordered.map(\.template).joined(separator: "\\t")
            var cmd = "docker ps"
            if includeStopped { cmd += " -a" }
            cmd += " --format " + ShellQuote.quote(format)
            return cmd
        case .containerLogs:
            let c = container.trimmingCharacters(in: .whitespaces)
            guard !c.isEmpty, count >= 1 else { return nil }
            return "docker logs --tail \(count) " + ShellQuote.quote(c) + " 2>&1"
        case .readFile:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty else { return nil }
            var cmd: String
            switch readMode {
            case .all: cmd = "cat"
            case .reverse: cmd = "tac"
            case .head:
                guard count >= 1 else { return nil }
                cmd = "head -n \(count)"
            case .tail:
                guard count >= 1 else { return nil }
                cmd = "tail -n \(count)"
            case .follow: cmd = "tail -f"
            case .strings: cmd = "strings"
            case .pager: cmd = "more"
            }
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            if !cleaned.isEmpty {
                cmd += " " + cleaned.map { ShellQuote.glob($0) }.joined(separator: " ")
            }
            return cmd
        case .search:
            guard !text.isEmpty else { return nil }
            var cmd = "grep"
            if ignoreCase { cmd += " -i" }
            if invert { cmd += " -v" }
            cmd += useRegex ? " -E" : " -F"
            cmd += " -- " + ShellQuote.quote(text)
            return cmd
        case .replace:
            guard !text.isEmpty else { return nil }
            let pattern = "s/" + escapeFind(text) + "/" + escapeReplacement(replacement) + "/g"
            return "sed " + ShellQuote.quote(pattern)
        case .head:
            guard count >= 1 else { return nil }
            return "head -n \(count)"
        case .tail:
            guard count >= 1 else { return nil }
            return "tail -n \(count)"
        case .countLines:
            return "wc -l"
        case .sort:
            var cmd = "sort"
            if reverse { cmd += " -r" }
            if numeric { cmd += " -n" }
            return cmd
        case .unique:
            return "sort -u"
        case .currentDirectory:
            return "pwd"
        case .listDirectory:
            var opts = ""
            if showAll { opts += "a" }
            if longFormat { opts += "l" }
            if humanSizes { opts += "h" }
            if reverse { opts += "r" }
            if listSort == .size { opts += "S" }
            if listSort == .time { opts += "t" }
            let cleaned = cleanedPaths
            var cmd = "ls"
            if !opts.isEmpty { cmd += " -" + opts }
            if !cleaned.isEmpty {
                if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
                cmd += " " + cleaned.map { ShellQuote.glob($0) }.joined(separator: " ")
            }
            return cmd
        case .changeDirectory, .directoryStack:
            return nil
        case .makeDirectory:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            var cmd = "mkdir"
            if createParents { cmd += " -p" }
            if p.hasPrefix("-") { cmd += " --" }
            cmd += " " + ShellQuote.path(p)
            return cmd
        case .removeDirectory:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            var cmd = "rmdir"
            if createParents { cmd += " -p" }
            if p.hasPrefix("-") { cmd += " --" }
            cmd += " " + ShellQuote.path(p)
            return cmd
        case .manual:
            let t = topic.trimmingCharacters(in: .whitespaces)
            guard !t.isEmpty else { return nil }
            switch manualMode {
            case .full:
                var cmd = "MANPAGER=cat MANWIDTH=80 man"
                if (1...9).contains(section) { cmd += " \(section)" }
                cmd += " " + ShellQuote.quote(t) + " | col -bx"
                return cmd
            case .summary:
                return "whatis " + ShellQuote.quote(t)
            case .keyword:
                return "man -k " + ShellQuote.quote(t)
            case .location:
                return "whereis -m " + ShellQuote.quote(t)
            }
        case .text:
            let trimmed = text.trimmingCharacters(in: .newlines)
            guard !trimmed.isEmpty else { return nil }
            if !trimmed.contains("\n") {
                return "echo " + ShellQuote.quote(trimmed)
            }
            return "cat " + ShellQuote.heredoc(trimmed).redirect
        case .saveToFile:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            return (append ? ">> " : "> ") + ShellQuote.path(p)
        case .fileType:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty else { return nil }
            var cmd = "file"
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            cmd += " " + cleaned.map { ShellQuote.glob($0) }.joined(separator: " ")
            return cmd
        case .download:
            let u = url.trimmingCharacters(in: .whitespaces)
            guard u.hasPrefix("http://") || u.hasPrefix("https://") || u.hasPrefix("ftp://") else { return nil }
            return "wget " + ShellQuote.quote(u)
        case .touchFile:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty else { return nil }
            var cmd = "touch"
            if setTime {
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "en_US_POSIX")
                formatter.dateFormat = "yyyyMMddHHmm"
                cmd += " -t " + formatter.string(from: time)
            }
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            cmd += " " + cleaned.map { ShellQuote.path($0) }.joined(separator: " ")
            return cmd
        case .copy:
            let cleaned = cleanedPaths
            let dest = path.trimmingCharacters(in: .whitespaces)
            guard !cleaned.isEmpty, !dest.isEmpty else { return nil }
            var cmd = "cp"
            if recursive { cmd += " -r" }
            if cleaned.contains(where: { $0.hasPrefix("-") }) || dest.hasPrefix("-") { cmd += " --" }
            cmd += " " + cleaned.map { ShellQuote.glob($0) }.joined(separator: " ")
            cmd += " " + ShellQuote.path(dest)
            return cmd
        case .move:
            let cleaned = cleanedPaths
            let dest = path.trimmingCharacters(in: .whitespaces)
            guard !cleaned.isEmpty, !dest.isEmpty else { return nil }
            var cmd = "mv"
            if cleaned.contains(where: { $0.hasPrefix("-") }) || dest.hasPrefix("-") { cmd += " --" }
            cmd += " " + cleaned.map { ShellQuote.glob($0) }.joined(separator: " ")
            cmd += " " + ShellQuote.path(dest)
            return cmd
        case .remove:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty else { return nil }
            var cmd = "rm"
            if recursive && force { cmd += " -rf" }
            else if recursive { cmd += " -r" }
            else if force { cmd += " -f" }
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            cmd += " " + cleaned.map { ShellQuote.glob($0) }.joined(separator: " ")
            return cmd
        case .rename:
            guard !text.isEmpty else { return nil }
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty else { return nil }
            var find = ""
            for ch in text {
                if "\\/.*+?()[]{}^$|".contains(ch) {
                    find.append("\\")
                }
                find.append(ch)
            }
            if onlyAtEnd { find += "$" }
            var repl = ""
            for ch in replacement {
                if "\\/$@&".contains(ch) {
                    repl.append("\\")
                }
                repl.append(ch)
            }
            let expr = "s/" + find + "/" + repl + "/"
            var cmd = "rename " + ShellQuote.quote(expr)
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            cmd += " " + cleaned.map { ShellQuote.glob($0) }.joined(separator: " ")
            return cmd
        // 【Claude 準備】06a 先新增拼塊種類、06b 才寫指令：暫時讓新種類回傳 nil，06b 會拿掉這兩行
        default:
            return nil
        }
    }
}
```

```swift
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