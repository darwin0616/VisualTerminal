import Foundation
import Testing
@testable import VisualTerminalCore

@Suite struct CommandHistoryTests {
    private func sample(_ commands: [String], limit: Int = 1000) -> CommandHistory<Int> {
        var h = CommandHistory<Int>(limit: limit)
        for (i, c) in commands.enumerated() { h.add(c, item: i) }
        return h
    }

    @Test func find() {
        let h = sample(["echo a", "ls -l", "echo b", "pwd"])
        #expect(h.find(.last)?.command == "pwd" && h.find(.number(2))?.item == 1)
        #expect(h.find(.prefix("e"))?.command == "echo b", "最近的一個")
        #expect(h.find(.containing("-l"))?.command == "ls -l" && h.find(.containing("cho a"))?.number == 1)
        #expect([HistoryEvent.number(0), .number(5), .prefix("x"), .prefix(""), .containing("")].allSatisfy { h.find($0) == nil })
        #expect(CommandHistory<Int>().find(.last) == nil)
        #expect([HistoryEvent.last, .number(55), .prefix("e"), .containing("42")].map(\.description) == ["!!", "!55", "!e", "!?42"])
    }

    @Test func listingMatchesBash() {
        let h = sample(["echo a", "ls", "pwd"])
        #expect(h.listing() == "    1  echo a\n    2  ls\n    3  pwd\n")
        #expect(h.listing(2) == "    2  ls\n    3  pwd\n" && h.listing(99) == h.listing() && h.listing(0) == "")
    }

    @Test func limit() {
        var h = sample(["a", "b", "c"], limit: 2)
        #expect(h.listing() == "    2  b\n    3  c\n", "編號不會重新計算")
        h.add("d", item: 9)
        #expect(h.entries.map(\.number) == [3, 4])
        h.limit = 1
        #expect(h.entries.map(\.command) == ["d"])
        h.limit = 0; h.add("e", item: 0)
        #expect(h.entries.isEmpty)
    }

    @Test func historyVariablesAreAskedOnlyWhenUsed() {
        let s = ShellSession(runner: LocalShell(shellPath: "/bin/bash"), home: "/usr", shell: .bash)
        #expect(s.prefixed("pwd") == "cd -- /usr || exit 1; pwd")
        #expect(s.prefixed("echo \"$HISTSIZE\"").contains("bash -ic"))
        let z = ShellSession(runner: LocalShell(), home: "/usr", shell: .zsh)
        #expect(!z.prefixed("echo \"$HISTSIZE\"").contains("bash -ic"))
    }
}
