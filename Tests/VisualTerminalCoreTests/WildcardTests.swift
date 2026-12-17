import Foundation
import Testing
@testable import VisualTerminalCore

@Suite struct WildcardTests {
    @Test func brackets() {
        let g = ShellQuote.glob
        for p in ["File[0-9]*", "file*[a-z]", "[!F]*", "[^F]*", "[fF]*[3A]", "f[iR]*[0-9]", "[[:upper:]]*", "?????", "[a-zA-Z]*[0-9]"] {
            #expect(g(p) == p && ShellQuote.hasWildcard(p), "\(p)")
        }
        #expect(g("my dir/[ab] $(id)") == "'my dir/'[ab]' $(id)'")
        #expect(g("~/[ab]") == "~/[ab]")
        for p in ["a[", "a[]", "[a b]", "[$(id)]", "[a;b]", "]a[", "[!]", "[`id`]", "[a/b]"] {
            #expect(g(p) == ShellQuote.path(p) && !ShellQuote.hasWildcard(p), "\(p)")
        }
        #expect(g("[a[b]") == "'[a'[b]", "不完整的 [ 後面還可以有完整的")
    }

    @Test func words() {
        let w = ShellQuote.globWords
        #expect(w("*") == "*" && w("  file*\n *.txt ") == "file* *.txt")
        #expect(w("$(id) a;b \"x\" *") == "'$(id)' 'a;b' '\"x\"' *" && w(" ") == "")
    }

    private func withDirectory(_ shell: String, _ kind: ShellKind, _ body: (ShellSession, String) async throws -> Void) async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("vt-glob-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("sub dir"), withIntermediateDirectories: true)
        for f in ["file1", "file 2", "fileA", "-rf", "new\nline"] { try Data().write(to: dir.appendingPathComponent(f)) }
        try FileManager.default.createSymbolicLink(atPath: dir.path + "/link", withDestinationPath: "/nonexistent")
        defer { try? FileManager.default.removeItem(at: dir) }
        try await body(ShellSession(runner: LocalShell(shellPath: shell), home: dir.path, shell: kind), dir.path)
    }

    @Test(arguments: [("/bin/bash", ShellKind.bash), ("/bin/zsh", .zsh)]) func matches(_ shell: String, _ kind: ShellKind) async throws {
        try await withDirectory(shell, kind) { s, dir in
            func m(_ p: String...) async throws -> [String] { try await s.matches(p) }
            let sorted = try await m("file*").sorted(), two = try await m("file[0-9]", "fileA")
            #expect(sorted == ["file 2", "file1", "fileA"] && two == ["file1", "fileA"])
            let special = try await m("s*", "l*", "n*"), dash = try await m("*rf")
            #expect(special == ["sub dir/", "link", "new\nline"], "目錄有 /、失效的連結也列出、檔名有換行")
            #expect(dash == ["-rf"])
            let none = try await m("nosuch*", "$(touch hacked)*"), empty = try await s.matches([])
            #expect(none.isEmpty && empty.isEmpty && !FileManager.default.fileExists(atPath: dir + "/hacked"))
            s.setTrace(true); s.setNounset(true)
            let traced = try await m("file1*")
            #expect(traced == ["file1"], "set -x 不會混進來")
        }
    }
}
