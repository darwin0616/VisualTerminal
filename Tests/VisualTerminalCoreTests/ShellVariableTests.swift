import Foundation
import Testing
@testable import VisualTerminalCore

/// 第 14 章：變數的效果留到下一個指令。只在這台 Mac 的 shell 裡設定變數，不改動任何檔案。
@Suite struct ShellVariableTests {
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

    // 這台 Mac 的 bash 是 3.2（沒有 declare -- 以外的差別）；伺服器的 bash 5 由 vt-exercises 14 驗證
    @Test(arguments: [("/bin/zsh", ShellKind.zsh), ("/bin/bash", .bash)])
    func variablesAreKept(path: String, kind: ShellKind) async throws {
        let s = ShellSession(runner: LocalShell(shellPath: path), home: "/usr", shell: kind)
        var r = try await collect(s.runLine("answer=42", variables: ["answer"]))
        #expect(r.out == "" && r.err == "" && r.code == 0)
        #expect(s.variables == [ShellVariable(name: "answer", value: "42")])
        r = try await collect(s.run("echo \"$answer\"; env | grep -c ^answer="))
        #expect(r.out == "42\n0\n", "看得到，但沒有匯出：\(r)")
        // 匯出既有的變數、一行設定兩個、值由 shell 代入
        _ = try await collect(s.runLine("export answer ; copy=\"$answer!\" ; export two='a b'\\''c\n$x'", variables: ["answer", "copy", "two"]))
        #expect(s.variables == [.init(name: "answer", value: "42", exported: true), .init(name: "copy", value: "42!"),
                                .init(name: "two", value: "a b'c\n$x", exported: true)])
        r = try await collect(s.run("printf '[%s]' \"$copy\" \"$two\"; env | grep ^answer="))
        #expect(r.out == "[42!][a b'c\n$x]answer=42\n")
        // 沒有執行到的設定不會記住；失敗時結束碼不變
        r = try await collect(s.runLine("false && answer=1", variables: ["answer"]))
        #expect(r.code == 1 && s.variables.first?.value == "42")
        // 移除：包括登入時就有的
        _ = try await collect(s.runLine("unset answer ; unset HOME", variables: ["answer", "HOME"]))
        #expect(s.variables.map(\.name) == ["copy", "two"])
        r = try await collect(s.run("echo \"[${answer-none}][${HOME-none}]\""))
        #expect(r.out == "[none][none]\n")
        _ = try await collect(s.runLine("HOME=/x", variables: ["HOME"]))
        r = try await collect(s.run("echo $HOME"))
        #expect(r.out == "/x\n" && s.cwd == "/usr")
    }

    @Test func readonlyIsNotRemembered() async throws {
        let s = ShellSession(runner: LocalShell(shellPath: "/bin/bash"), home: "/usr", shell: .bash)
        let r = try await collect(s.runLine("UID=5", variables: ["UID"]))
        #expect(r.err.contains("readonly") && s.variables.isEmpty)
        #expect(try await collect(s.run("echo ok")).out == "ok\n")
        _ = try await collect(s.runLine("x=1", variables: ["x; touch /tmp/no", "x"]))
        #expect(s.variables.map(\.name) == ["x"], "不合法的名稱不會放進指令")
    }

    @Test func listingHidesOurSetup() async throws {
        let s = ShellSession(runner: LocalShell(shellPath: "/bin/bash"), home: "/usr", shell: .bash)
        _ = try await collect(s.runLine("answer=42", variables: ["answer"]))
        s.setTrace(true)
        let r = try await collect(s.runLine("b=1", variables: ["b"]))
        #expect((r.out + r.err).contains("+ b=1") && !(r.out + r.err).contains("typeset"), "\(r)")
        s.setTrace(false)
        let list = try await collect(s.run("set")).out
        #expect(list.contains("\nanswer=42\n") && !list.contains("EXECUTION_STRING"))
    }

    @Test func prompt() async throws {
        let s = ShellSession(runner: LocalShell(), home: "/usr", shell: .zsh)
        #expect(s.promptRequest() == nil)
        _ = try await collect(s.runLine("PS1='%~ > '", variables: ["PS1"]))
        s.setTrace(true)
        let request = try #require(s.promptRequest())
        try await s.changeDirectory(.path("/etc"))
        #expect(await request() == "/usr > ", "用取得當時的位置")
        #expect(await s.promptRequest()?() == "/etc > ")
        #expect(ShellSession.plainPrompt("\u{01}\u{1b}[01;32m\u{02}me\u{01}\u{1b}[00m\u{02}$ ") == "me$ ")
    }

    @Test(arguments: [("/bin/zsh", ShellKind.zsh), ("/bin/bash", .bash)])
    func nounset(path: String, kind: ShellKind) async throws {
        let s = ShellSession(runner: LocalShell(shellPath: path), home: "/usr", shell: kind)
        s.setNounset(true)
        var r = try await collect(s.run("echo \"$no_such_var\"; echo after"))
        #expect(r.out == "" && r.err.contains("no_such_var") && r.code != 0, "\(r)")
        // 回報（沒有 OLDPWD）不受 set -u 影響；失敗的整行不改變位置以外的狀態，結束碼保留
        r = try await collect(s.runLine("cd /etc && x=1", variables: ["x", "y"]))
        #expect(r.err == "" && r.code == 0 && s.cwd == "/etc" && s.variables.map(\.name) == ["x"], "\(r)")
        r = try await collect(s.runLine("x=2 ; echo \"$no_such_var\" ; x=3", variables: ["x"]))
        #expect(r.code != 0 && !r.out.contains("\u{1e}") && s.variables.first?.value != "3", "\(r)")
        s.setTrace(true)
        r = try await collect(s.runLine("echo hi"))
        #expect(r.out.hasSuffix("hi\n") && !(r.out + r.err).contains("set +xu"), "\(r)")
        s.setTrace(false); s.setNounset(false)
        r = try await collect(s.run("echo \"[$no_such_var]\""))
        #expect(r.out == "[]\n" && r.code == 0)
    }

    @Test func names() {
        #expect(["a", "_x1", "MyVar", "PS1"].allSatisfy(ShellSession.isValidVariableName))
        #expect(["", "1a", "a-b", "a b", "a=1", "變數", "é", "a;b"].allSatisfy { !ShellSession.isValidVariableName($0) })
    }

    @Test(arguments: [("Hello $USER", "\"Hello $USER\""), ("${varx}le${vary}re", "\"${varx}le${vary}re\""),
                      ("$(id) `id`", "\"\\$(id) \\`id\\`\""), ("a\"b\\c", "\"a\\\"b\\\\c\""), ("$5 $ ${", "\"\\$5 \\$ \\${\""),
                      ("${x:-$(id)}", "\"\\${x:-\\$(id)}\""), ("$USER", "\"$USER\""), ("$é", "\"\\$é\"")])
    func expanding(text: String, want: String) { #expect(ShellQuote.expanding(text) == want) }
}
