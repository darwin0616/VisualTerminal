import Foundation

/// 重複執行舊指令的寫法（第 16 章 shell history）
public enum HistoryEvent: Sendable, Equatable, CustomStringConvertible {
    case last                 // !!    上一個指令
    case number(Int)          // !55   第 55 個指令
    case prefix(String)       // !e    最近一個以 e 開頭的指令
    case containing(String)   // !?42  最近一個包含 42 的指令（和 Ctrl-r 搜尋相同）
    /// !l:s/1/3  找到的指令裡，第一個 1 換成 3（第 21 章）。舊文字與新文字不能有 / 或換行
    indirect case substitute(HistoryEvent, String, String)

    public var description: String {
        switch self {
        case .last: return "!!"
        case .number(let n): return "!\(n)"
        case .prefix(let s): return "!" + s
        case .containing(let s): return "!?" + s
        case .substitute(let e, let old, let new): return e.description + ":s/" + old + "/" + new
        }
    }

    /// 套用到找到的指令：一般就是原本的指令；取代時換掉第一個舊文字，找不到時是 nil（bash 的 substitution failed）
    public func applying(to command: String) -> String? {
        guard case .substitute(_, let old, let new) = self else { return command }
        guard !old.isEmpty, let r = command.range(of: old) else { return nil }
        return command.replacingCharacters(in: r, with: new)
    }

    /// 取代的文字可以用在 :s/舊/新 裡
    public static func isValidSubstitution(_ old: String, _ new: String) -> Bool {
        !old.isEmpty && !(old + new).contains("/") && !(old + new).contains("\n")
    }
}

/// 一個分頁的歷史紀錄。bash 的 history 只在互動的 shell 有效，SSH 的每個指令都是新的非互動 shell，所以由 App 記住。
/// Item 是重新執行需要的資料（App 放當時的拼塊）。只放在記憶體，不寫入伺服器的 ~/.bash_history。
public struct CommandHistory<Item: Sendable>: Sendable {
    public struct Entry: Sendable {
        public let number: Int      // 從 1 開始；舊的被刪掉後，編號不會重新計算
        public let command: String
        public let item: Item
    }

    public private(set) var entries: [Entry] = []
    private var next = 1
    /// 最多保留幾筆（HISTSIZE）；變小時馬上刪掉最舊的
    public var limit: Int { didSet { trim() } }

    public init(limit: Int = 1000) { self.limit = max(0, limit) }

    public mutating func add(_ command: String, item: Item) {
        entries.append(Entry(number: next, command: command, item: item))
        next += 1
        trim()
    }

    private mutating func trim() {
        if entries.count > max(0, limit) { entries.removeFirst(entries.count - max(0, limit)) }
    }

    /// 最近一個符合的指令；空的文字不符合任何指令
    public func find(_ event: HistoryEvent) -> Entry? {
        switch event {
        case .last: return entries.last
        case .number(let n): return entries.last { $0.number == n }
        case .prefix(let s): return s.isEmpty ? nil : entries.last { $0.command.hasPrefix(s) }
        case .containing(let s): return s.isEmpty ? nil : entries.last { $0.command.contains(s) }
        case .substitute(let e, _, _): return find(e)
        }
    }

    /// `history`（count 是 nil）或 `history 5` 的輸出，格式和 bash 相同：編號靠右 5 格、兩個空白、指令
    public func listing(_ count: Int? = nil) -> String {
        let shown = count.map { entries.suffix(max(0, $0)) } ?? entries[...]
        return shown.map { e in
            let n = String(e.number)
            return String(repeating: " ", count: max(0, 5 - n.count)) + n + "  " + e.command + "\n"
        }.joined()
    }
}
