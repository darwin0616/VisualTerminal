import Foundation
import Testing
@testable import VisualTerminalCore

@Suite struct LocalShellTests {
    let shell = LocalShell()

    @Test func stdoutAndExitCode() async throws {
        let r = try await shell.runCollecting("echo hello; echo 中文")
        #expect(r.stdout == "hello\n中文\n")
        #expect(r.exitCode == 0)
    }

    @Test func stderrAndNonZeroExit() async throws {
        let r = try await shell.runCollecting("echo oops >&2; exit 3")
        #expect(r.stderr == "oops\n")
        #expect(r.exitCode == 3)
    }

    @Test func pipelineWorks() async throws {
        let r = try await shell.runCollecting("printf 'b\\na\\nb\\n' | sort | uniq | wc -l")
        #expect(r.stdout.trimmingCharacters(in: .whitespacesAndNewlines) == "2")
    }

    @Test func runsInHomeDirectory() async throws {
        let r = try await shell.runCollecting("pwd")
        #expect(r.stdout.trimmingCharacters(in: .newlines) == NSHomeDirectory())
    }

    /// 登入 shell 會讀 ~/.zprofile：即使 app 的 PATH 很單純，也找得到 Homebrew 與 Docker Desktop 的指令
    @Test func loginShellLoadsProfilePath() async throws {
        let finderEnv = ["HOME": NSHomeDirectory(), "USER": NSUserName(), "PATH": "/usr/bin:/bin:/usr/sbin:/sbin"]
        let r = try await LocalShell(baseEnvironment: finderEnv).runCollecting("command -v docker || echo none")
        #expect(r.stdout.hasSuffix("/docker\n"))
    }

    @Test(arguments: ["it's", "$(touch /tmp/vt-pwned)", "`id`", "a; echo injected", "中文 'x' \"y\""])
    func quotedInputIsLiteral(_ s: String) async throws {
        let r = try await shell.runCollecting("printf %s " + ShellQuote.quote(s))
        #expect(r.stdout == s)
    }

    /// 停止執行：整條管線（zsh 與子程式）都要結束，stream 也要結束、不送結束碼
    @Test func cancelStopsWholePipeline() async throws {
        let marker = "vt-cancel-\(UUID().uuidString.prefix(8))"
        let task = Task {
            var events: [SSHOutput] = []
            for try await e in shell.run("sleep 30 | cat; echo \(marker)") { events.append(e) }
            return events
        }
        try await Task.sleep(for: .milliseconds(800))
        let before = try await shell.runCollecting("pgrep -f 'sleep 30' | wc -l")
        task.cancel()
        let events = try await task.value
        #expect(!events.contains(.exit(0)))
        #expect(!events.contains(.stdout("\(marker)\n")))
        try await Task.sleep(for: .milliseconds(300))
        let after = try await shell.runCollecting("pgrep -f 'sleep 30' | wc -l")
        #expect(Int(after.stdout.trimmingCharacters(in: .whitespacesAndNewlines))! <
                Int(before.stdout.trimmingCharacters(in: .whitespacesAndNewlines))!)
    }
}
