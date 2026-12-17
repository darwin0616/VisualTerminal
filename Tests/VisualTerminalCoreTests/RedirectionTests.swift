import Foundation
import Testing
@testable import VisualTerminalCore

@Suite struct RedirectionTests {
    @Test(arguments: [("/bin/bash", ShellKind.bash), ("/bin/zsh", .zsh)]) func noclobber(_ shell: String, _ kind: ShellKind) async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("vt-redirect-\(UUID().uuidString)").path
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(atPath: dir) }
        let s = ShellSession(runner: LocalShell(shellPath: shell), home: dir, shell: kind)
        func content() throws -> String { try String(contentsOfFile: dir + "/a", encoding: .utf8) }
        #expect(s.prefixed("pwd") == "cd -- \(ShellQuote.quote(dir)) || exit 1; pwd", "沒開啟時和原本相同")
        s.setNoclobber(true)
        let first = try await s.runCollecting("echo 1 > a"), second = try await s.runCollecting("echo 2 > a")
        #expect(first.exitCode == 0 && second.exitCode != 0 && s.noclobber)
        #expect(try content() == "1\n")
        let more = try await s.runCollecting("echo 3 >> a; echo 4 >> new; echo x > /dev/null")
        #expect(more.exitCode == 0 && more.stderr.isEmpty, "附加、附加到新檔案、/dev/null 不受影響：\(more.stderr)")
        let forced = try await s.runCollecting("echo 5 >| a")
        #expect(forced.exitCode == 0)
        #expect(try content() == "5\n")
        s.setTrace(true); s.setNounset(true)
        var code: Int32?, out = ""
        for try await e in s.runLine("x=1 ; cd /", variables: ["x"]) { if case .exit(let c) = e { code = c }; if case .stdout(let t) = e { out += t } }
        #expect(code == 0 && s.cwd == "/" && s.variables.map(\.name) == ["x"], "回報位置與變數不受影響：\(out)")
        s.setNoclobber(false)
        #expect(!s.prefixed("pwd").contains("noclobber"))
    }

    @Test func options() {
        let e = ShellQuote.expanding
        #expect(e("$-") == "\"$-\"" && e("a $- b") == "\"a $- b\"")
        #expect(e("US$-5") == "\"US\\$-5\"" && e("$-a") == "\"\\$-a\"" && e("$") == "\"\\$\"")
    }
}
