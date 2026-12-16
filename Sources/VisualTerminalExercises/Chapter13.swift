import Foundation
import VisualTerminalCore

/// linuxfun 第 13 章 control operators：13.9 practice 的 10 題（解答見 13.10）
/// 第 0 題是規則：「每一題都用一行指令完成」。第 6 題在家目錄建立 test42、第 9 題建立再刪除 file55。
public let chapter13 = Chapter(
    number: 13,
    title: "control operators",
    setup: "for f in test42 file55 etc; do if [ -e \"$f\" ]; then echo \"家目錄已經有 $f，為了避免覆蓋，請先移走再執行練習\" >&2; exit 1; fi; done",
    teardown: "rm -f test42 file55",
    exercises: [
        Exercise(1, "When you type passwd, which file is executed ?", zh: "輸入 passwd 時，執行的是哪個檔案？",
                 book: "which passwd", steps: [.run("which passwd")],
                 note: "「指令類型」拼塊：which") { c in
            expect(c.output == "/usr/bin/passwd\n", c.output)
        },
        Exercise(2, "What kind of file is that ?", zh: "那是什麼類型的檔案？",
                 book: "file /usr/bin/passwd", steps: [.run("file /usr/bin/passwd")],
                 note: "「檔案類型」拼塊。setuid 的意思是執行時暫時有檔案擁有者（root）的權限，才能改密碼檔") { c in
            expect(c.output.hasPrefix("/usr/bin/passwd: setuid ELF 64-bit"), c.output)
        },
        Exercise(3, "Execute the pwd command twice. (remember 0.)", zh: "執行 pwd 兩次（用一行指令）。",
                 book: "pwd ; pwd", steps: [.line("pwd ; pwd")],
                 note: "新的連接拼塊「然後（;）」：前一段結束後，不管成功或失敗都執行下一段") { c in
            expect(c.output == "\(c.home)\n\(c.home)\n", c.output)
        },
        Exercise(4, "Execute ls after cd /etc, but only if cd /etc did not error.", zh: "cd /etc 沒有錯誤時，才執行 ls。",
                 book: "cd /etc && ls", steps: [.line("cd /etc && ls")],
                 note: "新的連接拼塊「成功才（&&）」。整行由 shell 執行，cd 的效果會留下來：之後的目前位置是 /etc") { c in
            expect(c.lines.contains("passwd") && c.lines.contains("hostname"), "應該列出 /etc 的內容：\(c.output.prefix(200))")
                + expect(c.session.cwd == "/etc" && c.session.previous == c.home, "之後的位置應該是 /etc：\(c.session.cwd)")
        },
        Exercise(5, "Execute cd /etc after cd etc, but only if cd etc fails.", zh: "cd etc 失敗時，才執行 cd /etc。",
                 book: "cd etc || cd /etc", steps: [.cd(.home), .line("cd etc || cd /etc")],
                 note: "新的連接拼塊「失敗才（||）」。先回家目錄（上一題已經在 /etc），家目錄沒有 etc，所以會失敗再切到 /etc") { c in
            expect(c.output.contains("cd: etc: No such file or directory"), "cd etc 應該失敗：\(c.output)")
                + expect(c.results[0].cwdAfter == c.home && c.session.cwd == "/etc", "之後的位置應該是 /etc：\(c.session.cwd)")
        },
        Exercise(6, "Echo it worked when touch test42 works, and echo it failed when the touch failed. All on one command line as a normal user (not root). Test this line in your home directory and in /bin/ .",
                 zh: "touch test42 成功時顯示 it worked，失敗時顯示 it failed。用一行指令，在家目錄和 /bin 各試一次。",
                 book: "cd ; touch test42 && echo it worked || echo it failed\ncd /bin; touch test42 && echo it worked || echo it failed",
                 steps: [.line("cd ; touch test42 && echo 'it worked' || echo 'it failed'"),
                         .line("cd /bin ; touch test42 && echo 'it worked' || echo 'it failed'")],
                 note: "三種連接拼塊一起用。一般使用者不能寫 /bin，所以第二行顯示 Permission denied 和 it failed；整行的結束碼是最後一個 echo 的 0") { c in
            let made = try await c.verify("test -f ~/test42 && test ! -e /bin/test42; echo $?").stdout
            return expect(c.results[0].output == "it worked\n" && c.results[0].cwdAfter == c.home, "家目錄應該成功：\(c.results[0].output)")
                + expect(c.output.contains("cannot touch 'test42': Permission denied") && c.output.contains("it failed\n") && !c.output.contains("it worked"), "/bin 應該失敗：\(c.output)")
                + expect(made == "0\n" && c.session.cwd == "/bin", "應該只有家目錄有 test42，之後在 /bin：\(c.session.cwd)")
        },
        Exercise(7, "Execute sleep 6, what is this command doing ?", zh: "執行 sleep 6，這個指令做了什麼？",
                 book: "（說明：暫停 6 秒）", steps: [.run("sleep 6")],
                 note: "新拼塊「等待（sleep）」：沒有輸出，6 秒後才結束") { c in
            expect(c.output.isEmpty && (5.9...9).contains(c.results[0].seconds), "應該等 6 秒：\(c.results[0].seconds)")
        },
        Exercise(8, "Execute sleep 200 in background (do not wait for it to finish).", zh: "在背景執行 sleep 200（不等它結束）。",
                 book: "sleep 200 &", steps: [.background("sleep 200"), .run("pwd")],
                 note: "新拼塊「背景執行（&）」。執行後馬上可以執行下一個指令（這裡用 pwd 確認）；背景的指令留在紀錄裡繼續跑，可以單獨停止") { c in
            let alive = try await c.verify("pgrep -u \"$(id -u)\" -fx 'sleep 200' | wc -l").stdout
            return expect(c.results.map(\.seconds).reduce(0, +) < 5 && c.output == "/bin\n", "不應該等 sleep 結束：\(c.results.map(\.seconds))")
                + expect(alive.trimmingCharacters(in: .whitespacesAndNewlines) == "1", "sleep 200 應該還在執行：\(alive)")
        },
        Exercise(9, "Write a command line that executes rm file55. Your command line should print 'success' if file55 is removed, and print 'failed' if there was a problem.",
                 zh: "寫一行指令執行 rm file55：刪除成功顯示 success，有問題顯示 failed。",
                 book: "rm file55 && echo success || echo failed",
                 steps: [.cd(.home), .run("touch file55"),
                         .line("rm file55 && echo success || echo failed"), .line("rm file55 && echo success || echo failed")],
                 note: "先建立 file55，同一行執行兩次：第一次成功，第二次檔案已經不在，顯示 failed") { c in
            expect(c.results[2].output == "success\n", "第一次應該成功：\(c.results[2].output)")
                + expect(c.output.contains("cannot remove 'file55': No such file or directory") && c.output.contains("failed\n") && !c.output.contains("success"), "第二次應該失敗：\(c.output)")
        },
        Exercise(10, "Use echo to display \"Hello World with strange' characters \\ * [ } ~ \\\\ .\" (including all quotes)",
                 zh: "用 echo 顯示 \"Hello World with strange' characters \\ * [ } ~ \\\\ .\"（包括所有引號）。",
                 book: "echo \\\"Hello World with strange\\' characters \\\\ \\* \\[ \\} \\~ \\\\\\\\ \\. \\\"",
                 steps: [.run("echo '\"Hello World with strange'\\'' characters \\ * [ } ~ \\\\ .\"'")],
                 note: "「輸入文字」拼塊：照要顯示的樣子輸入，App 自動加單引號（只有單引號本身要寫成 '\\''），不需要自己加反斜線") { c in
            expect(c.output == "\"Hello World with strange' characters \\ * [ } ~ \\\\ .\"\n", c.output)
        },
    ]
)
