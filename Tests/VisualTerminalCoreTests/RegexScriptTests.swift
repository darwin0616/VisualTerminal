import Foundation
import Testing
@testable import VisualTerminalCore

@Suite struct RegexScriptTests {
    @Test func delimiter() {
        #expect(RegexScript.substitution("Sun", "Mon") == "s/Sun/Mon/")
        #expect(RegexScript.substitution("\\(Sun\\)", "\\1ny", flags: "g") == "s/\\(Sun\\)/\\1ny/g")
        #expect(RegexScript.substitution("a/b", "c") == "s|a/b|c|")
        #expect(RegexScript.substitution("i\\|a", "/") == "s:i\\|a:/:")
        #expect(RegexScript.substitution("/|:_#,!@%~", "x") == nil)
        #expect(RegexScript.substitution("", "x") == nil)
        #expect(RegexScript.substitution("a\nb", "x") == nil)
        #expect(RegexScript.substitution("a", "x", flags: "e") == nil)
    }

    /// 選出的分隔字元，sed 真的照字面處理
    @Test func sedAgrees() async throws {
        for (p, r, input, want) in [("a/b", "[&]", "xa/by", "x[a/b]y"), ("o\\{2,3\\}", "A", "loool", "lAl"), ("\\(Sun\\)", "\\1ny \\1", "Sunday", "Sunny Sunday"), ("a|b", "|", "a|b", "|")] {
            let s = try #require(RegexScript.substitution(p, r))
            let out = try await LocalShell().runCollecting("echo " + ShellQuote.quote(input) + " | sed " + ShellQuote.quote(s)).stdout
            #expect(out == want + "\n", "\(s)")
        }
    }

    @Test func historySubstitution() {
        var h = CommandHistory<String>()
        h.add("mkdir hist", item: ""); h.add("ls -l file1", item: ""); h.add("echo 11", item: "")
        let e = HistoryEvent.substitute(.prefix("l"), "1", "3")
        #expect(e.description == "!l:s/1/3")
        #expect(HistoryEvent.substitute(.number(2), "1", "2").description == "!2:s/1/2")
        #expect(h.find(e)?.command == "ls -l file1")
        #expect(e.applying(to: "ls -l file1") == "ls -l file3")
        #expect(e.applying(to: "echo 11") == "echo 31")
        #expect(e.applying(to: "ls") == nil)
        #expect(HistoryEvent.last.applying(to: "ls") == "ls")
        #expect(HistoryEvent.isValidSubstitution("1", "") && !HistoryEvent.isValidSubstitution("", "a") && !HistoryEvent.isValidSubstitution("a/", "b"))
    }
}
