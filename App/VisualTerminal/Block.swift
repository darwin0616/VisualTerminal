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
