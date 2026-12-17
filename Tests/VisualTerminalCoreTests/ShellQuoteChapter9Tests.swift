import Foundation
import Testing
@testable import VisualTerminalCore

@Suite struct GlobAndHeredocTests {
    @Test func globKeepsWildcardsOnly() {
        #expect(ShellQuote.glob("/etc/*.conf") == "/etc/*.conf")
        #expect(ShellQuote.glob("*.conf") == "*.conf")
        #expect(ShellQuote.glob("~/touched/*") == "~/touched/*")
        #expect(ShellQuote.glob("~/my files/*.txt") == "~/'my files/'*.txt")
        #expect(ShellQuote.glob("$(id)*") == "'$(id)'*")
        #expect(ShellQuote.glob("file?.txt") == "file?.txt")
        #expect(ShellQuote.glob("[ab]*") == "[ab]*")   // 第 17 章起 [ ] 也會展開（原本加引號）
        #expect(ShellQuote.glob("a b") == ShellQuote.path("a b"))
        #expect(ShellQuote.glob("~") == "~")
        #expect(ShellQuote.glob("") == "''")
    }

    @Test func globExpandsInRealShell() async throws {
        let dir = NSTemporaryDirectory() + "vt-glob-\(UUID().uuidString.prefix(6))"
        for f in ["a.conf", "b c.conf", "x.txt", "$(touch PWN).conf"] {
            try FileManager.default.createDirectory(atPath: dir + "/sub dir", withIntermediateDirectories: true)
            FileManager.default.createFile(atPath: dir + "/sub dir/" + f, contents: nil)
        }
        defer { try? FileManager.default.removeItem(atPath: dir) }
        let r = try await LocalShell().runCollecting("cd " + ShellQuote.quote(dir) + " && printf '%s|' " + ShellQuote.glob("sub dir/*.conf"))
        #expect(r.stdout == "sub dir/$(touch PWN).conf|sub dir/a.conf|sub dir/b c.conf|")
        #expect(!FileManager.default.fileExists(atPath: dir + "/PWN"))
    }

    @Test func heredocMarkers() {
        let h = ShellQuote.heredoc("One\nTwo")
        #expect(h.redirect == "<<'EOF'" && h.trailer == "\nOne\nTwo\nEOF")
        let h2 = ShellQuote.heredoc("EOF\nEOF1\n")
        #expect(h2.redirect == "<<'EOF2'" && h2.trailer == "\nEOF\nEOF1\nEOF2")
    }

    @Test func heredocWritesExactText() async throws {
        let text = "One\n$HOME `id` 'q' \"d\"\n\\n\nEOF\n"
        let h = ShellQuote.heredoc(text)
        let r = try await LocalShell().runCollecting("cat " + h.redirect + " | tr a-z A-Z" + h.trailer)
        #expect(r.stdout == text.uppercased() && r.exitCode == 0)
    }
}
