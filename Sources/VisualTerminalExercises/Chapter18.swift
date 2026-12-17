import Foundation
import VisualTerminalCore

private let players = "Justine Henin\nVenus Williams\nSerena Williams\nMartina Hingis\nKim Clijsters"

/// linuxfun 第 18 章 I/O redirection：18.9 practice 的 6 題（解答見 18.10，課本解答的題號從第 3 題起多 1）。
/// 在家目錄建立 etc.txt、tailing.txt、tennis.txt，結束時刪除。
public let chapter18 = Chapter(
    number: 18,
    title: "I/O redirection",
    setup: "test ! -e etc.txt && test ! -e tailing.txt && test ! -e tennis.txt",
    teardown: "rm -f etc.txt tailing.txt tennis.txt",
    exercises: [
        Exercise(1, "Activate the noclobber shell option.", zh: "開啟 noclobber（不覆蓋已經存在的檔案）。",
                 book: "set -o noclobber\nset -C", steps: [.noclobber(true)],
                 note: "新拼塊「保護檔案」") { c in
            expect(c.session.noclobber, "沒有開啟")
        },
        Exercise(2, "Verify that noclobber is active by repeating an ls on /etc/ with redirected output to a file.",
                 zh: "把 ls /etc 存到同一個檔案兩次，確認 noclobber 有效。",
                 book: "ls /etc > etc.txt\nls /etc > etc.txt (should not work)",
                 steps: [.run("ls /etc > etc.txt"), .mayFail(.run("ls /etc > etc.txt"))],
                 note: "第二次應該失敗") { c in
            let saved = try await c.verify("ls /etc | cmp - ~/etc.txt")
            return expect(c.results[1].exitCode == 1 && c.output.contains("cannot overwrite existing file"), c.output)
                + expect(saved.exitCode == 0, "etc.txt 的內容不對")
        },
        Exercise(3, "When listing all shell options, which character represents the noclobber option ?",
                 zh: "列出 shell 選項時，哪個字元代表 noclobber？", book: "echo $- (noclobber is visible as C)",
                 steps: [.run("echo \"$-\"")],
                 note: "答案是 C。「代入變數」現在也接受 $-") { c in
            expect(c.output.contains("C") && c.lines.count == 1, c.output)
        },
        Exercise(4, "Deactivate the noclobber option.", zh: "關閉 noclobber。", book: "set +o noclobber",
                 steps: [.noclobber(false), .run("echo \"$-\""), .run("ls /etc > etc.txt")],
                 note: "再看一次 $-，並確認又可以覆蓋") { c in
            expect(!c.session.noclobber && !c.results[1].output.contains("C") && c.results[2].exitCode == 0, "\(c.results.map(\.output))")
        },
        Exercise(5, "Make sure you have two shells open on the same computer. Create an empty tailing.txt file. Then type tail -f tailing.txt. Use the second shell to append a line of text to that file. Verify that the first shell displays this line.",
                 zh: "開兩個終端機：一個用 tail -f 看 tailing.txt，另一個附加文字，確認看得到新增的內容。",
                 book: "> tailing.txt\ntail -f tailing.txt\necho hello >> tailing.txt\necho world >> tailing.txt",
                 steps: [.run("touch tailing.txt"), .start("tail -f tailing.txt"), .run("echo hello >> tailing.txt"),
                         .run("echo world >> tailing.txt"), .stop],
                 note: "用「建立空檔」代替課本的 > tailing.txt") { c in
            expect(c.output == "hello\nworld\n", c.output)
        },
        Exercise(6, "Create a file that contains the names of five people. Use cat and output redirection to create the file and use a here document to end the input.",
                 zh: "用 cat 與 here document 建立有五個人名的檔案。",
                 book: "cat > tennis.txt << ace\nJustine Henin\n…\nace\ncat tennis.txt",
                 steps: [.run("cat <<'EOF' > tennis.txt\n" + players + "\nEOF"), .run("cat tennis.txt")],
                 note: "「輸入文字」多行時會自動用 here document，結束記號是 EOF") { c in
            expect(c.output == players + "\n", c.output)
        },
    ]
)
