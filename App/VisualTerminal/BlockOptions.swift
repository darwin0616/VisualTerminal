// File: BlockOptions.swift
// 拼塊參數用的選項（容器欄位、目錄目標、讀取方式、排序…）與目錄操作
import Foundation
import VisualTerminalCore

enum ContainerColumn: String, CaseIterable, Identifiable, Sendable {
    case name, image, status, ports

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name: return "名稱"
        case .image: return "映像"
        case .status: return "狀態"
        case .ports: return "Port"
        }
    }

    var template: String {
        switch self {
        case .name: return "{{.Names}}"
        case .image: return "{{.Image}}"
        case .status: return "{{.Status}}"
        case .ports: return "{{.Ports}}"
        }
    }
}

enum DirectoryTargetKind: String, CaseIterable, Identifiable, Sendable {
    case home, parent, root, previous, path

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "家目錄"
        case .parent: return "上一層"
        case .root: return "根目錄"
        case .previous: return "上一個位置"
        case .path: return "指定路徑"
        }
    }
}

enum StackAction: String, CaseIterable, Identifiable, Sendable {
    case push, pop

    var id: String { rawValue }

    var title: String {
        switch self {
        case .push: return "推入並切換（pushd）"
        case .pop: return "取出並返回（popd）"
        }
    }
}

enum ManualMode: String, CaseIterable, Identifiable, Sendable {
    case full, summary, keyword, location

    var id: String { rawValue }

    var title: String {
        switch self {
        case .full: return "完整說明（man）"
        case .summary: return "一行簡介（whatis）"
        case .keyword: return "關鍵字搜尋（man -k）"
        case .location: return "檔案位置（whereis）"
        }
    }
}

enum ReadMode: String, CaseIterable, Identifiable, Sendable {
    case all, reverse, head, tail, follow, strings, pager, redirect

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部內容（cat）"
        case .reverse: return "倒過來（tac）"
        case .head: return "前幾行（head）"
        case .tail: return "後幾行（tail）"
        case .follow: return "持續追蹤（tail -f）"
        case .strings: return "可讀字串（strings）"
        case .pager: return "分頁（more）"
        case .redirect: return "從檔案輸入（cat <）"
        }
    }
}

enum ListSort: String, CaseIterable, Identifiable, Sendable {
    case name, size, time

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name: return "名稱"
        case .size: return "大小"
        case .time: return "修改時間"
        }
    }
}

/// 由工作階段（ShellSession）處理、不是直接執行 shell 指令的操作：目錄、別名、set -x
enum DirectoryAction: Equatable, Sendable {
    case cd(DirectoryTarget)
    case pushd(String)
    case popd
    case alias(String, String)   // 建立別名：名稱、內容
    case unalias(String)         // 移除別名
    case trace(Bool)             // true：set -x；false：set +x
    case nounset(Bool)           // true：set -u；false：set +u
    case history(Int?)           // history（nil：全部）或 history 5
    case again(HistoryEvent)     // 重複執行：!!、!55、!e、!?42
    case noclobber(Bool)         // true：set -o noclobber；false：set +o noclobber
}

enum ByteFormat: String, CaseIterable, Identifiable, Sendable {
    case octal, character, hex

    var id: String { rawValue }

    var title: String {
        switch self {
        case .octal: return "八進位"
        case .character: return "字元（-c）"
        case .hex: return "十六進位（-t x1）"
        }
    }
}

enum CommandTypeMode: String, CaseIterable, Identifiable, Sendable {
    case type, all, which

    var id: String { rawValue }

    var title: String {
        switch self {
        case .type: return "類型（type）"
        case .all: return "全部同名的指令（type -a）"
        case .which: return "程式位置（which）"
        }
    }
}

enum AliasMode: String, CaseIterable, Identifiable, Sendable {
    case list, query, define, remove, run

    var id: String { rawValue }

    var title: String {
        switch self {
        case .list: return "列出全部"
        case .query: return "查詢"
        case .define: return "建立"
        case .remove: return "移除"
        case .run: return "執行"
        }
    }
}

enum VariableMode: String, CaseIterable, Identifiable, Sendable {
    case set, export, unset

    var id: String { rawValue }

    var title: String {
        switch self {
        case .set: return "設定"
        case .export: return "匯出"
        case .unset: return "移除"
        }
    }
}

enum VariableScope: String, CaseIterable, Identifiable, Sendable {
    case all, exported

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部（set）"
        case .exported: return "已匯出（env）"
        }
    }
}

enum RepeatMode: String, CaseIterable, Identifiable, Sendable {
    case last, number, prefix, containing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .last: return "上一個（!!）"
        case .number: return "編號（!5）"
        case .prefix: return "開頭是（!e）"
        case .containing: return "包含（!?字）"
        }
    }
}

enum ErrorMode: String, CaseIterable, Identifiable, Sendable {
    case discard, file, merge

    var id: String { rawValue }

    var title: String {
        switch self {
        case .discard: return "丟掉（2> /dev/null）"
        case .file: return "存到檔案（2>）"
        case .merge: return "併入輸出（2>&1）"
        }
    }
}

enum TranslateMode: String, CaseIterable, Identifiable, Sendable {
    case replace, delete, keep, squeeze

    var id: String { rawValue }

    var title: String {
        switch self {
        case .replace: return "換成"
        case .delete: return "刪除（-d）"
        case .keep: return "只保留（-cd）"
        case .squeeze: return "合併重複（-s）"
        }
    }
}

enum CompareMode: String, CaseIterable, Identifiable, Sendable {
    case all, common, onlyInput, onlyFile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部（三欄）"
        case .common: return "兩邊都有（-12）"
        case .onlyInput: return "只在前面的結果（-23）"
        case .onlyFile: return "只在檔案（-13）"
        }
    }
}

enum NetworkTool: String, CaseIterable, Identifiable, Sendable {
    case ifconfig, ip

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ifconfig: return "ifconfig"
        case .ip: return "ip addr"
        }
    }
}

enum CountMode: String, CaseIterable, Identifiable, Sendable {
    case lines, words, bytes, all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lines: return "行數（-l）"
        case .words: return "字數（-w）"
        case .bytes: return "位元組（-c）"
        case .all: return "全部"
        }
    }
}

enum UniqueMode: String, CaseIterable, Identifiable, Sendable {
    case sorted, adjacent, counted

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sorted: return "排序並去除重複（sort -u）"
        case .adjacent: return "去除相鄰的重複（uniq）"
        case .counted: return "計算次數（uniq -c）"
        }
    }
}

enum ContextMode: String, CaseIterable, Identifiable, Sendable {
    case none, after, before, both

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "只有符合的行"
        case .after: return "加上後面（-A）"
        case .before: return "加上前面（-B）"
        case .both: return "前後都加（-C）"
        }
    }
}
