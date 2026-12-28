import Foundation
import Testing
@testable import VisualTerminalCore

@Suite struct UserNameTests {
    @Test func valid() {
        for s in ["valentina", "tester", "_svc", "a", "web-01", "a_b", String(repeating: "a", count: 32)] { #expect(ShellQuote.isValidUserName(s), "\(s)") }
        for s in ["", "-x", "1abc", "Laura", "a b", "a;id", "$(id)", "tänia", "a.b", "ａ", String(repeating: "a", count: 33)] { #expect(!ShellQuote.isValidUserName(s), "\(s)") }
    }
}
