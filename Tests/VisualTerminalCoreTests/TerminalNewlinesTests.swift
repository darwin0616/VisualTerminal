import Testing
@testable import VisualTerminalCore

@Suite struct TerminalNewlinesTests {
    @Test func convertsCRLF() {
        var n = TerminalNewlines()
        #expect(n.convert("/dev/pts/0\r\ntester\r\n") == "/dev/pts/0\ntester\n")
        #expect(n.flush() == nil)
    }

    @Test func crlfSplitAcrossChunks() {
        var n = TerminalNewlines()
        #expect(n.convert("Hello\r") == "Hello")
        #expect(n.convert("\nWorld\r\n") == "\nWorld\n")
    }

    @Test func loneCRIsKept() {
        var n = TerminalNewlines()
        #expect(n.convert("50%\r100%") == "50%\r100%")
        #expect(n.convert("done\r") == "done")
        #expect(n.flush() == "\r")
        #expect(n.flush() == nil)
    }
}
