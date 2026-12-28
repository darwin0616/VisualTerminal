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
    case all, reverse, head, tail, follow, strings, pager, redirect, gzip, bzip2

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
        case .gzip: return "gzip 壓縮檔（zcat）"
        case .bzip2: return "bzip2 壓縮檔（bzcat）"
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

enum FindType: String, CaseIterable, Identifiable, Sendable {
    case any, file, directory, link

    var id: String { rawValue }

    var title: String {
        switch self {
        case .any: return "全部"
        case .file: return "檔案"
        case .directory: return "目錄"
        case .link: return "符號連結"
        }
    }
}

enum FindTimeMode: String, CaseIterable, Identifiable, Sendable {
    case any, dates, files

    var id: String { rawValue }

    var title: String {
        switch self {
        case .any: return "不限"
        case .dates: return "選日期"
        case .files: return "和檔案比較"
        }
    }
}

enum FindAction: String, CaseIterable, Identifiable, Sendable {
    case list, copy, move, remove

    var id: String { rawValue }

    var title: String {
        switch self {
        case .list: return "只列出"
        case .copy: return "複製"
        case .move: return "移動或改名"
        case .remove: return "刪除"
        }
    }
}

enum CompressTool: String, CaseIterable, Identifiable, Sendable {
    case gzip, bzip2

    var id: String { rawValue }

    var title: String {
        switch self {
        case .gzip: return "gzip（.gz）"
        case .bzip2: return "bzip2（.bz2）"
        }
    }
}

enum DateMode: String, CaseIterable, Identifiable, Sendable {
    case full, ymd, seconds, custom, convert

    var id: String { rawValue }

    var title: String {
        switch self {
        case .full: return "完整"
        case .ymd: return "年/月/日"
        case .seconds: return "Unix 秒數"
        case .custom: return "自訂格式"
        case .convert: return "換算秒數"
        }
    }
}

enum CalendarMode: String, CaseIterable, Identifiable, Sendable {
    case current, month, year

    var id: String { rawValue }

    var title: String {
        switch self {
        case .current: return "這個月"
        case .month: return "指定月份"
        case .year: return "整年"
        }
    }
}

enum RegexSyntax: String, CaseIterable, Identifiable, Sendable {
    case basic, extended, perl

    var id: String { rawValue }

    var title: String {
        switch self {
        case .basic: return "基本（BRE）"
        case .extended: return "延伸（ERE）"
        case .perl: return "Perl（PCRE）"
        }
    }
}

enum ModeWho: String, CaseIterable, Identifiable, Sendable {
    case unspecified, user, group, others, all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .unspecified: return "不指定"
        case .user: return "自己（u）"
        case .group: return "群組（g）"
        case .others: return "其他人（o）"
        case .all: return "所有人（a）"
        }
    }

    var letter: String {
        switch self {
        case .unspecified: return ""
        case .user: return "u"
        case .group: return "g"
        case .others: return "o"
        case .all: return "a"
        }
    }
}

enum ModeOperation: String, CaseIterable, Identifiable, Sendable {
    case add, remove, assign

    var id: String { rawValue }

    var title: String {
        switch self {
        case .add: return "加上（+）"
        case .remove: return "拿掉（-）"
        case .assign: return "設成（=）"
        }
    }

    var symbol: String {
        switch self {
        case .add: return "+"
        case .remove: return "-"
        case .assign: return "="
        }
    }
}

enum ScriptMode: String, CaseIterable, Identifiable, Sendable {
    case direct, bash, trace, source, dot

    var id: String { rawValue }

    var title: String {
        switch self {
        case .direct: return "直接執行（./檔名）"
        case .bash: return "用 bash 執行（bash 檔名）"
        case .trace: return "追蹤每一行（bash -x）"
        case .source: return "在目前的 shell 執行（source）"
        case .dot: return "在目前的 shell 執行（.）"
        }
    }
}

enum IdentityTool: String, CaseIterable, Identifiable, Sendable {
    case whoami, id

    var id: String { rawValue }

    var title: String {
        switch self {
        case .whoami: return "帳號名稱（whoami）"
        case .id: return "編號與群組（id）"
        }
    }
}

enum UsersTool: String, CaseIterable, Identifiable, Sendable {
    case who, w

    var id: String { rawValue }

    var title: String {
        switch self {
        case .who: return "登入的使用者（who）"
        case .w: return "加上正在執行的指令（w）"
        }
    }
}
