import Foundation
import Testing
@testable import VisualTerminalCore

@Suite struct FindTests {
    @Test func placeholder() {
        #expect(ShellQuote.placeholder("{}") == "{}")
        #expect(ShellQuote.placeholder("{}l") == "{}l")
        #expect(ShellQuote.placeholder("backup/") == "backup/")
        #expect(ShellQuote.placeholder("~/b/") == "~/b/")
        #expect(ShellQuote.placeholder("{} b") == "'{} b'")
        #expect(ShellQuote.placeholder("{};id") == "'{};id'")
        #expect(ShellQuote.placeholder("$(id){}") == "'$(id){}'")
    }

    /// 檔名有空白、換行、引號時，-exec 仍然正確；found 用 NUL 分隔
    @Test func foundAndExec() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("vt-find-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        for n in ["a b.htm", "x\ny.htm", "it's.htm", "no.txt"] { try Data().write(to: dir.appendingPathComponent(n)) }
        let s = try await ShellSession.start(LocalShell())
        let q = ShellQuote.quote(dir.path)
        let files = try await s.found("find \(q) -name '*.htm' -print0")
        #expect(Set(files.map { $0.replacingOccurrences(of: dir.path + "/", with: "") }) == ["a b.htm", "x\ny.htm", "it's.htm"])
        let none = try await s.found("find \(q) -name '*.zip' -print0")
        #expect(none.isEmpty)
        await #expect(throws: (any Error).self) { try await s.found("find \(q)/nope -print0") }
        _ = try await LocalShell().runCollecting("find \(q) -name '*.htm' -exec mv {} \(ShellQuote.placeholder("{}l")) \\;")
        let after = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        #expect(Set(after) == ["a b.html", "x\ny.html", "it's.html", "no.txt"])
    }
}
