import Foundation
import Testing
@testable import VisualTerminalCore

@Suite struct ColumnListTests {
    @Test func valid() {
        for s in ["1", "1,3", "2-7", "3-", "-2", "1,3-5,9-", "4-4"] { #expect(ShellQuote.isColumnList(s), "\(s)") }
        for s in ["", "0", "-", "1,", ",1", "a", "1 ,3", "5-2", "0-3", "-0", "1;id", "1--2", "$(id)", "１"] { #expect(!ShellQuote.isColumnList(s), "\(s)") }
    }

    /// 接受的清單，cut 也都接受
    @Test func cutAgrees() async throws {
        for s in ["1", "1,3", "2-7", "3-", "-2", "1,3-5,9-"] {
            let r = try await LocalShell().runCollecting("echo a:b:c:d | cut -d: -f" + s)
            #expect(r.exitCode == 0, "\(s)：\(r.stderr)")
        }
    }
}
