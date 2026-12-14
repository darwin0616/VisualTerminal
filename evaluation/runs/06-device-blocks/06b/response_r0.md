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
                if "\\\\/.*+?()[]{}^$|".contains(ch) {
                    find.append("\\")
                }
                find.append(ch)
            }
            if onlyAtEnd { find += "$" }
            var repl = ""
            for ch in replacement {
                if "\\\\/$@&".contains(ch) {
                    repl.append("\\")
                }
                repl.append(ch)
            }
            let expr = "s/" + find + "/" + repl + "/"
            var cmd = "rename " + ShellQuote.quote(expr)
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            cmd += " " + cleaned.map { ShellQuote.glob($0) }.joined(separator: " ")
            return cmd
        case .copyBytes:
            let src = source.trimmingCharacters(in: .whitespaces)
            let dst = path.trimmingCharacters(in: .whitespaces)
            guard !src.isEmpty, !dst.isEmpty, count >= 1, blockSize >= 1 else { return nil }
            guard !dst.hasPrefix("/dev/") else { return nil }
            return "dd " + ShellQuote.operand("if", src) + " " + ShellQuote.operand("of", dst) + " count=\(count) bs=\(blockSize)"
        case .byteDump:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty else { return nil }
            var cmd = "od"
            switch byteFormat {
            case .character: cmd += " -c"
            case .hex: cmd += " -t x1"
            case .octal: break
            }
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            cmd += " " + cleaned.map { ShellQuote.glob($0) }.joined(separator: " ")
            return cmd
        case .terminalDevice:
            var cmd = "tty; who am i"
            if keepOpen { cmd += "; sleep infinity" }
            return cmd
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