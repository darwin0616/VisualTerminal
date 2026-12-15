import Foundation
import Testing
@testable import VisualTerminalCore

/// 第 12 章：別名、set -x、鍵盤輸入。只在這台 Mac 的暫存目錄執行 echo、read，不改動任何檔案。
@Suite(.serialized) struct ShellAliasTests {
    @Test func prefixWithoutAliasesIsUnchanged() {
        let s = ShellSession(runner: LocalShell(), home: "/home/tester")
        #expect(s.prefixed("ls") == "cd -- /home/tester || exit 1; ls")
    }

    @Test func prefixForBash() async throws {
        let s = ShellSession(runner: LocalShell(), home: "/home/tester", shell: .bash)
        // 不經過伺服器，直接看組出來的字串：先把狀態設好
        s.setTrace(true)
        #expect(s.prefixed("ls") == "cd -- /home/tester || exit 1\nexec 3>&1\nBASH_XTRACEFD=3\nset -x\nls")
        s.setTrace(false)
        #expect(s.prefixed("ls") == "cd -- /home/tester || exit 1; ls")
    }

    @Test func aliasNames() {
        for ok in ["city", "ll", "l.", "g++", "my_cmd", "rm"] { #expect(ShellSession.isValidAliasName(ok), "\(ok)") }
        for bad in ["", "-x", "a b", "a=b", "a'b", "a/b", "$x", "城市", "a;b"] { #expect(!ShellSession.isValidAliasName(bad), "\(bad)") }
    }

    /// zsh -c 會先解析整段：同一段定義的別名要用 eval 才會生效
    @Test func aliasWorksInZsh() async throws {
        let s = ShellSession(runner: LocalShell(), home: NSTemporaryDirectory(), shell: .zsh)
        let def = try await s.defineAlias("city", "echo Antwerp")
        #expect(def.exitCode == 0)
        #expect(s.aliases == [ShellAlias(name: "city", value: "echo Antwerp")])
        #expect(s.prefixed("city").hasSuffix("\nalias city='echo Antwerp'\neval city"))
        let r = try await collect(s, "city")
        #expect(r.out == "Antwerp\n")
        // 取代同名的別名，順序不變
        try await s.defineAlias("ll", "ls -l")
        try await s.defineAlias("city", "echo Gent")
        #expect(s.aliases.map(\.name) == ["city", "ll"])
        #expect(try await collect(s, "city").out == "Gent\n")
        // set -x：追蹤印在 stderr
        s.setTrace(true)
        let t = try await collect(s, "city")
        #expect(t.out == "Gent\n" && t.err.contains("echo Gent"))
        s.setTrace(false)
        // 移除
        #expect(try await s.removeAlias("city").exitCode == 0)
        #expect(s.aliases.map(\.name) == ["ll"])
        let gone = try await s.removeAlias("city")
        #expect(gone.exitCode != 0)
        #expect(s.aliases.map(\.name) == ["ll"])
    }

    /// bash（測試伺服器的 shell）：要 shopt -s expand_aliases
    @Test func aliasWorksInBash() async throws {
        let s = ShellSession(runner: LocalShell(shellPath: "/bin/bash"), home: NSTemporaryDirectory(), shell: .bash)
        try await s.defineAlias("city", "echo Antwerp")
        s.setTrace(true)
        let r = try await collect(s, "city")
        let p = try await collect(s, "city | tr a-z A-Z")
        let major = try await LocalShell(shellPath: "/bin/bash").runCollecting("echo ${BASH_VERSINFO[0]}${BASH_VERSINFO[1]}").stdout
        if (Int(major.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0) >= 41 {
            // bash 4.1 以上（測試伺服器）：追蹤寫到 stdout 的副本，排在結果前面；管線的下一個指令收不到 + 行
            #expect(r.out == "+ echo Antwerp\nAntwerp\n")
            #expect(r.err == "")
            #expect(p.out.contains("ANTWERP\n") && p.out.contains("+ echo Antwerp\n") && !p.out.contains("+ ECHO"))
        } else {
            // macOS 內建 bash 3.2 沒有 BASH_XTRACEFD：追蹤仍在 stderr（順序不保證，但內容正確）
            #expect(r.out == "Antwerp\n")
            #expect(r.err == "+ echo Antwerp\n")
            #expect(p.out == "ANTWERP\n" && p.err.contains("+ echo Antwerp\n"))
        }
    }

    @Test func invalidAliasIsRejected() async {
        let s = ShellSession(runner: LocalShell(), home: NSTemporaryDirectory(), shell: .zsh)
        await #expect(throws: ShellSessionError.invalidAliasName("a b")) { try await s.defineAlias("a b", "ls") }
        await #expect(throws: ShellSessionError.invalidAliasValue) { try await s.defineAlias("x", " ") }
        await #expect(throws: ShellSessionError.invalidAliasValue) { try await s.defineAlias("x", "ls\nrm") }
        #expect(s.aliases.isEmpty)
    }

    @Test func startDetectsShell() async throws {
        #expect(try await ShellSession.start(LocalShell()).shell == .zsh)
        #expect(try await ShellSession.start(LocalShell(shellPath: "/bin/bash")).shell == .bash)
        #expect(try await ShellSession.start(LocalShell(shellPath: "/bin/sh")).shell == .bash)   // macOS 的 sh 是 bash
    }

    /// 鍵盤輸入：送出的文字到 stdin，輸入結束時送 EOF
    @Test func inputReachesStdin() async throws {
        let (input, keys) = AsyncStream.makeStream(of: String.self)
        let stream = LocalShell().run("read a; echo \"got:$a\"; cat; echo end", input: input)
        keys.yield("y\n")
        keys.yield("rest\n")
        keys.finish()
        var out = "", code: Int32?
        for try await e in stream {
            if case .stdout(let s) = e { out += s }
            if case .exit(let c) = e { code = c }
        }
        #expect(out == "got:y\nrest\nend\n")
        #expect(code == 0)
    }

    /// 指令不讀輸入、先結束：之後送的輸入丟掉，不會卡住或讓 app 收到 SIGPIPE
    @Test func inputAfterExitIsDropped() async throws {
        let (input, keys) = AsyncStream.makeStream(of: String.self)
        var out = ""
        for try await e in LocalShell().run("echo done", input: input) { if case .stdout(let s) = e { out += s } }
        keys.yield("late\n")
        keys.finish()
        #expect(out == "done\n")
    }

    private func collect(_ s: ShellSession, _ c: String) async throws -> (out: String, err: String) {
        var out = "", err = ""
        for try await e in s.run(c) {
            if case .stdout(let x) = e { out += x }
            if case .stderr(let x) = e { err += x }
        }
        return (out, err)
    }
}
