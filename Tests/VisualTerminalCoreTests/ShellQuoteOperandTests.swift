import Foundation
import Testing
@testable import VisualTerminalCore

@Suite struct OperandTests {
    @Test func plainAndQuoted() {
        #expect(ShellQuote.operand("if", "/dev/zero") == "if=/dev/zero")
        #expect(ShellQuote.operand("of", "zeroes.txt") == "of=zeroes.txt")
        #expect(ShellQuote.operand("of", "a b.txt") == "of='a b.txt'")
        #expect(ShellQuote.operand("of", "$(id)") == "of='$(id)'")
    }

    @Test func homeIsExpandedByEveryShell() {
        #expect(ShellQuote.operand("of", "~") == "of=\"$HOME\"")
        #expect(ShellQuote.operand("of", "~/") == "of=\"$HOME\"/")
        #expect(ShellQuote.operand("of", "~/a b.txt") == "of=\"$HOME\"/'a b.txt'")
    }

    /// 在這台 Mac 的 zsh 與 sh 實際展開，確認結果都是家目錄底下的檔案
    @Test func expandsInZshAndSh() throws {
        for shell in ["/bin/zsh", "/bin/sh"] {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: shell)
            p.arguments = ["-c", "printf %s " + ShellQuote.operand("of", "~/a b.txt")]
            let out = Pipe(); p.standardOutput = out
            try p.run(); p.waitUntilExit()
            let s = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            #expect(s == "of=" + NSHomeDirectory() + "/a b.txt", "\(shell)：\(s)")
        }
    }
}
