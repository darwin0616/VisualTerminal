import Foundation
import Testing
@testable import VisualTerminalCore

@Suite struct ShellPathTests {
    @Test func tildeIsKeptOutsideQuotes() {
        #expect(ShellQuote.path("~") == "~")
        #expect(ShellQuote.path("~/") == "~/")
        #expect(ShellQuote.path("~/a b") == "~/'a b'")
        #expect(ShellQuote.path("~/dir1/dir2") == "~/dir1/dir2")
        #expect(ShellQuote.path("/etc") == "/etc")
        #expect(ShellQuote.path("..") == "..")
        #expect(ShellQuote.path("~other") == "'~other'")
        #expect(ShellQuote.path("~/$(id)") == "~/'$(id)'")
    }

    @Test func expandsToHomeInRealShell() async throws {
        let r = try await LocalShell().runCollecting("printf '%s|' " + ShellQuote.path("~") + " " + ShellQuote.path("~/a b; id"))
        #expect(r.stdout == "\(NSHomeDirectory())|\(NSHomeDirectory())/a b; id|")
    }
}

@Suite(.serialized) struct ShellSessionTests {
    /// 暫存資料夾：含空白與刁鑽名稱的子目錄
    static func sandbox() throws -> String {
        let base = NSTemporaryDirectory() + "vt-session-\(UUID().uuidString.prefix(6))"
        for d in ["a/b/c", "with space", "$(touch PWN)", "it's"] {
            try FileManager.default.createDirectory(atPath: base + "/" + d, withIntermediateDirectories: true)
        }
        return base
    }

    @Test func startsAtHome() async throws {
        let s = try await ShellSession.start(LocalShell())
        #expect(s.home == NSHomeDirectory())
        #expect(s.cwd == s.home && s.displayCwd == "~" && s.previous == nil)
        let r = try await s.runCollecting("pwd")
        #expect(r.stdout == s.home + "\n")
    }

    @Test func changeDirectoryPersistsAcrossCommands() async throws {
        let base = try Self.sandbox()
        defer { try? FileManager.default.removeItem(atPath: base) }
        let s = try await ShellSession.start(LocalShell())
        try await s.changeDirectory(.path(base))
        #expect(s.cwd == base)
        #expect(try await s.runCollecting("pwd").stdout == base + "\n")
        try await s.changeDirectory(.path("a/b"))                 // 相對路徑
        #expect(s.cwd == base + "/a/b")
        try await s.changeDirectory(.parent)
        #expect(s.cwd == base + "/a")
        try await s.changeDirectory(.previous)                    // cd -
        #expect(s.cwd == base + "/a/b" && s.previous == base + "/a")
        try await s.changeDirectory(.root)
        #expect(s.cwd == "/" && s.displayCwd == "/")
        try await s.changeDirectory(.home)
        #expect(s.cwd == s.home)
    }

    @Test func trickyDirectoryNamesAreLiteral() async throws {
        let base = try Self.sandbox()
        defer { try? FileManager.default.removeItem(atPath: base) }
        let s = try await ShellSession.start(LocalShell())
        for name in ["with space", "$(touch PWN)", "it's"] {
            try await s.changeDirectory(.path(base + "/" + name))
            #expect(s.cwd == base + "/" + name)
            #expect(try await s.runCollecting("pwd").stdout == base + "/" + name + "\n")
        }
        #expect(!FileManager.default.fileExists(atPath: base + "/PWN"))
        #expect(!FileManager.default.fileExists(atPath: base + "/$(touch PWN)/PWN"))
    }

    @Test func failedChangeKeepsPosition() async throws {
        let s = try await ShellSession.start(LocalShell())
        await #expect(throws: ShellSessionError.self) { try await s.changeDirectory(.path("/no/such/dir")) }
        #expect(s.cwd == s.home && s.previous == nil)
        do { try await s.changeDirectory(.path("/no/such/dir")) } catch {
            #expect(error.localizedDescription.hasPrefix("無法切換到 /no/such/dir："))
        }
        await #expect(throws: ShellSessionError.noPreviousDirectory) { try await s.changeDirectory(.previous) }
    }

    /// 目前位置被刪除後：指令不會跑到別的目錄去執行
    @Test func deletedCwdStopsCommand() async throws {
        let base = try Self.sandbox()
        let s = try await ShellSession.start(LocalShell())
        try await s.changeDirectory(.path(base + "/a"))
        try FileManager.default.removeItem(atPath: base)
        let r = try await s.runCollecting("echo SHOULD-NOT-RUN")
        #expect(r.exitCode == 1 && !r.stdout.contains("SHOULD-NOT-RUN") && !r.stderr.isEmpty)
    }

    @Test func pushdPopd() async throws {
        let s = try await ShellSession.start(LocalShell())
        try await s.changeDirectory(.path("/bin"))
        #expect(try await s.pushDirectory("/usr") == ["/usr", "/bin"])
        #expect(try await s.pushDirectory("/tmp") == ["/tmp", "/usr", "/bin"])
        #expect(try await s.popDirectory() == ["/usr", "/bin"])
        #expect(s.cwd == "/usr")
        #expect(try await s.popDirectory() == ["/bin"])
        #expect(s.cwd == "/bin")
        await #expect(throws: ShellSessionError.directoryStackEmpty) { try await s.popDirectory() }
        await #expect(throws: ShellSessionError.self) { try await s.pushDirectory("/no/such") }
        #expect(s.stack == ["/bin"])
    }

    @Test func displayAbbreviatesHome() {
        let s = ShellSession(runner: LocalShell(), home: "/home/tester")
        #expect(s.display("/home/tester") == "~")
        #expect(s.display("/home/tester/dir1/dir2") == "~/dir1/dir2")
        #expect(s.display("/home/testerX") == "/home/testerX")
        #expect(s.display("/etc") == "/etc")
    }
}
