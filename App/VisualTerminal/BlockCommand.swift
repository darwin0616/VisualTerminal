// File: BlockCommand.swift
// 每種拼塊組出的 shell 指令（逐字規定，見 steps/ 的規格與 vt-*-blocks 驗收）
import Foundation
import VisualTerminalCore

extension Block {
    var command: String? { command(embedding: nil) }

    /// 一個路徑參數：要展開萬用字元時用 glob，否則全部加引號
    private func pathArgument(_ p: String) -> String {
        expandWildcards ? ShellQuote.glob(p) : ShellQuote.path(p)
    }

    /// argument 是內嵌的參數，例如 `$(which passwd)`：照原樣接在指令最後（不加引號）；nil 是沒有內嵌
    func command(embedding argument: String?) -> String? {
        if argument != nil, !kind.acceptsEmbedded { return nil }
        let embedded = argument.map { " " + $0 } ?? ""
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
            guard !cleaned.isEmpty || argument != nil else { return nil }
            if readMode == .redirect {
                // < 只能接一個檔案，而且不展開萬用字元
                guard cleaned.count == 1, argument == nil else { return nil }
                return "cat < " + ShellQuote.path(cleaned[0])
            }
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
            case .redirect: return nil
            }
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            if !cleaned.isEmpty {
                cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            }
            return cmd + embedded
        case .search:
            guard !text.isEmpty else { return nil }
            var cmd = "grep"
            if ignoreCase { cmd += " -i" }
            if invert { cmd += " -v" }
            cmd += useRegex ? " -E" : " -F"
            if contextMode != .none {
                guard contextLines >= 1 else { return nil }
                switch contextMode {
                case .after: cmd += " -A\(contextLines)"
                case .before: cmd += " -B\(contextLines)"
                case .both: cmd += " -C\(contextLines)"
                default: break
                }
            }
            cmd += " -- " + ShellQuote.quote(text)
            return cmd
        case .replace:
            guard !text.isEmpty else { return nil }
            let pattern = "s/" + escapeFind(text) + "/" + escapeReplacement(replacement) + (replaceAll ? "/g" : "/")
            return "sed " + ShellQuote.quote(pattern)
        case .head:
            guard count >= 1 else { return nil }
            return "head -n \(count)"
        case .tail:
            guard count >= 1 else { return nil }
            return "tail -n \(count)"
        case .countLines:
            switch countMode {
            case .lines: return "wc -l"
            case .words: return "wc -w"
            case .bytes: return "wc -c"
            case .all: return "wc"
            }
        case .sort:
            var cmd = "sort"
            if reverse { cmd += " -r" }
            if numeric { cmd += " -n" }
            if sortColumn >= 1 { cmd += " -k\(sortColumn)" }
            return cmd
        case .unique:
            switch uniqueMode {
            case .sorted: return "sort -u"
            case .adjacent: return "uniq"
            case .counted: return "uniq -c"
            }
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
                cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            }
            return cmd + embedded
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
            guard !trimmed.isEmpty || argument != nil else { return nil }
            if expandVariables || expandFiles || !trimmed.contains("\n") {
                var cmd = useBinEcho ? "/bin/echo" : "echo"
                if noNewline { cmd += " -n" }
                if interpretEscapes { cmd += " -e" }
                if trimmed.isEmpty {
                    return cmd + embedded
                }
                let quoted = expandFiles ? ShellQuote.globWords(trimmed) : (expandVariables ? ShellQuote.expanding(trimmed) : ShellQuote.quote(trimmed))
                return cmd + " " + quoted + embedded
            }
            if argument != nil { return nil }
            return "cat " + ShellQuote.heredoc(trimmed).redirect
        case .saveToFile:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            let symbol = append ? ">> " : (forceOverwrite ? ">| " : "> ")
            var result = symbol + ShellQuote.path(p)
            if includeErrors { result += " 2>&1" }
            return result
        case .fileType:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty || argument != nil else { return nil }
            var cmd = "file"
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            if !cleaned.isEmpty {
                cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            }
            return cmd + embedded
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
            cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            cmd += " " + ShellQuote.path(dest)
            return cmd
        case .move:
            let cleaned = cleanedPaths
            let dest = path.trimmingCharacters(in: .whitespaces)
            guard !cleaned.isEmpty, !dest.isEmpty else { return nil }
            var cmd = "mv"
            if cleaned.contains(where: { $0.hasPrefix("-") }) || dest.hasPrefix("-") { cmd += " --" }
            cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            cmd += " " + ShellQuote.path(dest)
            return cmd
        case .remove:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty else { return nil }
            var cmd = "rm"
            if interactive { cmd += recursive ? " -ri" : " -i" }
            else if recursive && force { cmd += " -rf" }
            else if recursive { cmd += " -r" }
            else if force { cmd += " -f" }
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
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
            cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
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
            cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            return cmd
        case .terminalDevice:
            var cmd = "tty; who am i"
            if keepOpen { cmd += "; sleep infinity" }
            return cmd
        case .splitArguments:
            let raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !raw.isEmpty else { return nil }
            for bad in ["`", "$(", ";", "|", "&", "<", ">", "\n"] where raw.contains(bad) { return nil }
            return "printf '[%s]\\n' " + raw
        case .commandType:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty, !cleaned.contains(where: { $0.hasPrefix("-") }) else { return nil }
            let names = cleaned.map { ShellQuote.quote($0) }.joined(separator: " ")
            switch commandTypeMode {
            case .type: return "type " + names
            case .all: return "type -a " + names
            case .which: return "which " + names
            }
        case .alias:
            let name = aliasName.trimmingCharacters(in: .whitespaces)
            switch aliasMode {
            case .list:
                return "alias"
            case .query:
                guard ShellSession.isValidAliasName(name) else { return nil }
                return "alias " + name
            case .run:
                guard ShellSession.isValidAliasName(name) else { return nil }
                return name
            case .define, .remove:
                return nil
            }
        case .traceExpansion:
            return nil
        case .wait:
            guard seconds >= 1 else { return nil }
            return "sleep " + String(seconds)
        case .thenAlways, .thenSuccess, .thenFailure, .background:
            return nil
        case .variable:
            let name = variableName.trimmingCharacters(in: .whitespaces)
            guard ShellSession.isValidVariableName(name) else { return nil }
            switch variableMode {
            case .set:
                guard !variableValue.contains("\n") else { return nil }
                let value = expandVariables ? ShellQuote.expanding(variableValue) : ShellQuote.quote(variableValue)
                return (exportVariable ? "export " : "") + name + "=" + value
            case .export:
                return "export " + name
            case .unset:
                return "unset " + name
            }
        case .listVariables:
            switch variableScope {
            case .all: return "set"
            case .exported: return "env"
            }
        case .childShell:
            return "bash"
        case .embed, .unboundCheck, .historyList, .historyRepeat, .overwriteGuard:
            return nil
        case .errorOutput:
            switch errorMode {
            case .discard: return "2> /dev/null"
            case .merge: return "2>&1"
            case .file:
                let p = path.trimmingCharacters(in: .whitespaces)
                guard !p.isEmpty else { return nil }
                return (append ? "2>> " : "2> ") + ShellQuote.path(p)
            }
        case .cutColumns:
            let list = columnList.trimmingCharacters(in: .whitespaces)
            guard ShellQuote.isColumnList(list) else { return nil }
            if cutByCharacter {
                return "cut -c" + list
            }
            if delimiter.isEmpty {
                return "cut -f" + list
            }
            if delimiter.count == 1 && delimiter.first!.isASCII && delimiter != "\n" {
                return "cut -d" + ShellQuote.quote(delimiter) + " -f" + list
            }
            return nil
        case .translate:
            guard !text.isEmpty else { return nil }
            let from = (text.hasPrefix("-") ? "-- " : "") + ShellQuote.quote(text)
            switch translateMode {
            case .replace:
                guard !replacement.isEmpty else { return nil }
                return "tr " + from + " " + ShellQuote.quote(replacement)
            case .delete:
                return "tr -d " + from
            case .keep:
                return "tr -cd " + from
            case .squeeze:
                return "tr -s " + from
            }
        case .compareLines:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            let options: String
            switch compareMode {
            case .all: options = ""
            case .common: options = " -12"
            case .onlyInput: options = " -23"
            case .onlyFile: options = " -13"
            }
            let separator = p.hasPrefix("-") ? " -- - " : " - "
            return "comm" + options + separator + ShellQuote.path(p)
        case .tee:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            return "tee" + (append ? " -a" : "") + (p.hasPrefix("-") ? " --" : "") + " " + ShellQuote.path(p)
        case .onlineUsers:
            return "who"
        case .networkInfo:
            switch networkTool {
            case .ifconfig: return "/sbin/ifconfig"
            case .ip: return "ip addr"
            }
        }
    }
}
