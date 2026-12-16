import Foundation
import Testing
@testable import VisualTerminalCore

/// 第 13 章：一行多個指令（; && ||），cd 的效果留到下一個指令。只讀取這台 Mac 的目錄，不改動任何檔案。
@Suite struct ShellLineTests {
    private func collect(_ stream: AsyncThrowingStream<SSHOutput, Error>) async throws -> (out: String, err: String, code: Int32?) {
        var out = "", err = "", code: Int32?
        for try await e in stream {
            switch e {
            case .stdout(let s): out += s
            case .stderr(let s): err += s
            case .exit(let c): code = c
            }
        }
        return (out, err, code)
    }

    @Test(arguments: [("/bin/zsh", ShellKind.zsh), ("/bin/bash", .bash)])
    func directoryIsKept(path: String, kind: ShellKind) async throws {
        let s = ShellSession(runner: LocalShell(shellPath: path), home: "/usr", shell: kind)
        var r = try await collect(s.runLine("cd /etc && pwd"))
        #expect(r.out == "/etc\n" && r.err == "" && r.code == 0)
        #expect(s.cwd == "/etc" && s.previous == "/usr")
        // 第一個失敗才執行第二個；結束碼是整行的結果
        r = try await collect(s.runLine("cd no-such-dir || cd /usr/bin"))
        #expect(r.out == "" && r.err.contains("no-such-dir") && r.code == 0)
        #expect(s.cwd == "/usr/bin" && s.previous == "/etc")
        // 失敗時目前位置不變、結束碼不變
        r = try await collect(s.runLine("cd no-such-dir && pwd"))
        #expect(r.out == "" && r.code == 1 && s.cwd == "/usr/bin")
        // cd - 回到上一個位置（bash 會印出位置；zsh 只在互動模式印）
        r = try await collect(s.runLine("cd - ; echo end"))
        #expect(r.out == (kind == .bash ? "/etc\nend\n" : "end\n") && s.cwd == "/etc" && s.previous == "/usr/bin")
        r = try await collect(s.runLine("(exit 7)"))
        #expect(r.code == 7 && r.out == "")
        // 管線裡的 cd 在子 shell 執行，不影響目前位置
        r = try await collect(s.runLine("cd /usr/lib | cat ; pwd"))
        if kind == .bash { #expect(r.out == "/etc\n" && s.cwd == "/etc") }
    }

    @Test(arguments: [("/bin/zsh", ShellKind.zsh), ("/bin/bash", .bash)])
    func worksWithAliasAndTrace(path: String, kind: ShellKind) async throws {
        let s = ShellSession(runner: LocalShell(shellPath: path), home: "/usr", shell: kind)
        try await s.defineAlias("city", "echo Antwerp")
        s.setTrace(true)
        let r = try await collect(s.runLine("cd /etc && city"))
        #expect(r.out.hasSuffix("Antwerp\n") && s.cwd == "/etc")
        let all = r.out + r.err
        #expect(all.contains("echo Antwerp") && !all.contains("printf") && !all.contains("set +x") && !all.contains("\u{1e}"), "追蹤不應該出現回報的指令：\(all.debugDescription)")
    }

    @Test func inputReachesLine() async throws {
        let s = ShellSession(runner: LocalShell(), home: "/usr", shell: .zsh)
        let (stream, keys) = AsyncStream.makeStream(of: String.self)
        keys.yield("hello\n"); keys.finish()
        let r = try await collect(s.runLine("cd /etc && cat", input: stream))
        #expect(r.out == "hello\n" && s.cwd == "/etc")
    }

    @Test func noPreviousDirectory() async throws {
        let s = ShellSession(runner: LocalShell(shellPath: "/bin/bash"), home: "/usr", shell: .bash)
        let r = try await collect(s.runLine("cd - && pwd"))
        #expect(r.code == 1 && r.err.contains("OLDPWD") && s.cwd == "/usr")
    }

    @Test func reportSplitAcrossChunks() {
        let whole = "a\u{1e}b\n\u{1e}N1\u{1f}/etc\u{1f}/usr\u{1e}tail"
        for cut in 1..<whole.unicodeScalars.count {
            let u = Array(whole.unicodeScalars)
            var f = DirectoryReport(nonce: "N1"), out = ""
            for part in [u[..<cut], u[cut...]] {
                var s = ""; s.unicodeScalars.append(contentsOf: part)
                out += f.feed(s)
            }
            out += f.finish()
            #expect(out == "a\u{1e}b\ntail" && f.directories?.current == "/etc" && f.directories?.previous == "/usr", "切在 \(cut)")
        }
        var f = DirectoryReport(nonce: "N1")
        #expect(f.feed("x\u{1e}N1\u{1f}/et") == "x" && f.directories == nil)
        #expect(f.finish() == "\u{1e}N1\u{1f}/et")
    }
}
