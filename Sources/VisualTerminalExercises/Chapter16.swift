import Foundation
import VisualTerminalCore

private let answer = "The answer to the meaning of life, the universe and everything is 42"

/// linuxfun 第 16 章 shell history：16.12 practice 的 9 題（解答見 16.13）。
/// 不改動伺服器上的任何檔案（歷史紀錄由 App 記住，不寫入 ~/.bash_history）。
public let chapter16 = Chapter(
    number: 16,
    title: "shell history",
    setup: "true",
    teardown: "true",
    exercises: [
        Exercise(1, "Issue the command echo The answer to the meaning of life, the universe and everything is 42.",
                 zh: "執行 echo The answer to the meaning of life, the universe and everything is 42。",
                 book: "echo The answer to the meaning of life, the universe and everything is 42",
                 steps: [.run("echo '\(answer)'")]) { c in
            expect(c.output == answer + "\n", c.output)
        },
        Exercise(2, "Repeat the previous command using only two characters (there are two solutions!)",
                 zh: "只用兩個字元重複上一個指令（有兩種寫法）。",
                 book: "!!\nOR\n!e", steps: [.again(.last), .again(.prefix("e"))],
                 note: "新拼塊「重複執行」：上一個（!!）、以文字開頭（!e）。會放回當時的拼塊再執行，寫入或刪除一樣會先確認") { c in
            expect(c.results.map(\.output) == [answer + "\n", answer + "\n"], "\(c.results.map(\.output))")
        },
        Exercise(3, "Display the last 5 commands you typed.", zh: "顯示最近 5 個指令。",
                 book: "history 5", steps: [.history(5)],
                 note: "新拼塊「歷史紀錄」。和 bash 相同：!! 記下的是展開後的指令，history 本身也算一筆") { c in
            let line = "echo '\(answer)'"
            return expect(c.output == "    1  \(line)\n    2  \(line)\n    3  \(line)\n    4  history 5\n", c.output)
        },
        Exercise(4, "Issue the long echo from question 1 again, using the line numbers you received from the command in question 3.",
                 zh: "用第 3 題看到的編號，再執行一次第 1 題的 echo。",
                 book: "!55", steps: [.again(.number(1))],
                 note: "「重複執行」：編號") { c in
            expect(c.output == answer + "\n", c.output)
        },
        Exercise(5, "How many commands can be kept in memory for your current shell session ?",
                 zh: "目前的 shell 可以在記憶體保留幾個指令？",
                 book: "echo $HISTSIZE", steps: [.run("echo \"$HISTSIZE\"")],
                 note: "這個變數只有互動的 shell 才有，App 會補上和登入時相同的值。測試伺服器的 ~/.bashrc 設定為 1000") { c in
            expect(c.output == "1000\n", c.output)
        },
        Exercise(6, "Where are these commands stored when exiting the shell ?", zh: "離開 shell 時，這些指令存在哪裡？",
                 book: "echo $HISTFILE", steps: [.run("echo \"$HISTFILE\"")]) { c in
            expect(c.output == c.home + "/.bash_history\n", c.output)
        },
        Exercise(7, "How many commands can be written to the history file when exiting your current shell session ?",
                 zh: "離開 shell 時，最多可以寫入幾個指令到歷史檔？",
                 book: "echo $HISTFILESIZE", steps: [.run("echo \"$HISTFILESIZE\"")]) { c in
            expect(c.output == "2000\n", c.output)
        },
        Exercise(8, "Make sure your current bash shell remembers the next 5000 commands you type.",
                 zh: "讓目前的 shell 記住接下來的 5000 個指令。",
                 book: "HISTSIZE=5000", steps: [.variables("HISTSIZE=5000", names: ["HISTSIZE"]), .run("echo \"$HISTSIZE\"")],
                 note: "「變數」拼塊。App 的歷史紀錄也會跟著這個數字") { c in
            expect(c.output == "5000\n" && c.session.variables.contains(ShellVariable(name: "HISTSIZE", value: "5000")), c.output)
        },
        Exercise(9, "Open more than one console with the same user account. When is command history written to the history file ?",
                 zh: "用同一個帳號開兩個以上的終端機。歷史紀錄什麼時候寫入歷史檔？",
                 book: "when you type exit",
                 steps: [.run("MANPAGER=cat MANWIDTH=80 man bash | col -bx | grep -F -- 'history enabled exits'")],
                 note: "離開 shell 時才寫入，所以同時開的終端機看不到彼此的紀錄。App 的每個分頁也各自一份，但不會寫入伺服器的檔案") { c in
            let file = try await c.verify("test -e ~/.bash_history; echo $?").stdout
            return expect(c.output.contains("history enabled exits, the last $HISTSIZE lines"), c.output)
                + expect(file == "1\n", "不應該產生 ~/.bash_history")
        },
    ]
)
