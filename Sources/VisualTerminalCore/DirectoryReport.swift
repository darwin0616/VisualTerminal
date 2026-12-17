import Foundation

/// 從 stdout 取出 `ShellSession.runLine` 結束時的目錄回報（不顯示給使用者）：
/// `RS 代碼 US 目前目錄 US 上一個目錄 〔US 變數名稱 US 狀態 US 值〕… RS`（RS = 0x1E、US = 0x1F；代碼每次不同，一般輸出不會剛好相同）。
/// 輸出是一段一段收到的，回報可能被切成兩段，所以看起來像開頭的部分先留著。
struct DirectoryReport {
    private let head: String
    private var pending = ""
    /// 收到回報後才有值；上一個目錄是空字串時是 nil
    private(set) var directories: (current: String, previous: String?)?

    struct Variable: Equatable { let name: String, state: String, value: String }
    private(set) var variables: [Variable] = []

    init(nonce: String) { head = "\u{1e}" + nonce + "\u{1f}" }

    /// 收到一段輸出，回傳可以顯示的部分
    mutating func feed(_ text: String) -> String {
        pending += text
        var visible = ""
        while let start = pending.firstIndex(of: "\u{1e}") {
            visible += pending[..<start]
            pending = String(pending[start...])
            if pending.hasPrefix(head) {
                let body = pending.dropFirst(head.count)
                guard let end = body.firstIndex(of: "\u{1e}") else { return visible }   // 還沒收完
                let parts = body[..<end].split(separator: "\u{1f}", omittingEmptySubsequences: false).map(String.init)
                if parts.count >= 2, parts.count % 3 == 2, parts[0].hasPrefix("/") {
                    directories = (parts[0], parts[1].isEmpty ? nil : parts[1])
                    variables = stride(from: 2, to: parts.count, by: 3).map { Variable(name: parts[$0], state: parts[$0 + 1], value: parts[$0 + 2]) }
                }
                pending = String(body[body.index(after: end)...])
            } else if head.hasPrefix(pending) {
                return visible                                                           // 可能是回報的開頭
            } else {
                visible.append(pending.removeFirst())                                    // 只是剛好有 0x1E
            }
        }
        visible += pending
        pending = ""
        return visible
    }

    /// 輸出結束：把留著的部分原樣交出
    mutating func finish() -> String {
        defer { pending = "" }
        return pending
    }
}
