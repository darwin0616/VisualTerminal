import Foundation
import VisualTerminalCore

/// linuxfun 第 12 章 commands and arguments：12.9 practice 的 18 題（解答見 12.10）
/// 在家目錄執行；第 4、5、9 題建立再刪除 testfile。別名與 set -x 由工作階段記住（ShellSession）。
public let chapter12 = Chapter(
    number: 12,
    title: "commands and arguments",
    setup: "if [ -e testfile ]; then echo \"家目錄已經有 testfile，為了避免覆蓋，請先移走再執行練習\" >&2; exit 1; fi",
    teardown: "rm -f testfile",
    exercises: [
        Exercise(1, "How many arguments are in this line (not counting the command itself). touch '/etc/cron/cron.allow' 'file 42.txt' \"file 33.txt\"",
                 zh: "這一行（不算指令本身）有幾個參數？touch '/etc/cron/cron.allow' 'file 42.txt' \"file 33.txt\"",
                 book: "（只有答案：三個）",
                 steps: [.run("printf '[%s]\\n' '/etc/cron/cron.allow' 'file 42.txt' \"file 33.txt\"")],
                 note: "新拼塊「拆解參數」：照原樣填入參數（引號由使用者自己寫），每個參數顯示成一行 [ ]，數行數就是參數個數。不真的執行 touch（一般使用者不能寫 /etc）") { c in
            expect(c.output == "[/etc/cron/cron.allow]\n[file 42.txt]\n[file 33.txt]\n", "應該拆成三個參數、引號被 shell 拿掉：\(c.output.debugDescription)")
        },
        Exercise(2, "Is tac a shell builtin command ?", zh: "tac 是 shell 的內建指令嗎？",
                 book: "type tac", steps: [.run("type tac")],
                 note: "新拼塊「指令類型」：type") { c in
            expect(c.output == "tac is /usr/bin/tac\n", "tac 不是內建指令，是 /usr/bin/tac：\(c.output)")
        },
        Exercise(3, "Is there an existing alias for rm ?", zh: "rm 已經有別名了嗎？",
                 book: "alias rm", steps: [.mayFail(.run("alias rm"))],
                 note: "新拼塊「別名」：查詢。沒有這個別名時顯示 not found、結束碼 1，這就是答案") { c in
            expect(c.output.contains("alias: rm: not found") && c.results[0].exitCode == 1, "應該還沒有 rm 的別名：\(c.output)")
        },
        Exercise(4, "Read the man page of rm, make sure you understand the -i option of rm. Create and remove a file to test the -i option.",
                 zh: "讀 rm 的說明文件，了解 -i 選項。建立一個檔案，再用 rm -i 刪除它。",
                 book: "man rm ; touch testfile ; rm -i testfile",
                 steps: [.run("MANPAGER=cat MANWIDTH=80 man rm | col -bx"), .run("touch testfile"), .runWithInput("rm -i testfile", input: "y\n")],
                 note: "「刪除」拼塊加上 -i（逐一詢問）。rm 會問 remove regular empty file 'testfile'?，執行中在輸出紀錄下方輸入 y 回答") { c in
            let gone = try await c.verify("test -e ~/testfile; echo $?").stdout
            return expect(c.results[0].output.contains("prompt before every removal"), "說明文件應該有 -i 的說明")
                + expect(c.output == "rm: remove regular empty file 'testfile'? ", "rm 應該先詢問：\(c.output.debugDescription)")
                + expect(gone == "1\n", "回答 y 之後 testfile 應該被刪除")
        },
        Exercise(5, "Execute: alias rm='rm -i' . Test your alias with a test file. Does this work as expected ?",
                 zh: "執行 alias rm='rm -i'，再用測試檔案試試看。結果和預期相同嗎？",
                 book: "alias rm='rm -i' ; touch testfile ; rm testfile（會要求確認）",
                 steps: [.alias("rm", "rm -i"), .run("touch testfile"), .runWithInput("rm testfile", input: "y\n")],
                 note: "「別名」拼塊：建立。之後一般的「刪除」（沒有勾 -i）也會詢問，因為 rm 被換成 rm -i") { c in
            let gone = try await c.verify("test -e ~/testfile; echo $?").stdout
            return expect(c.session.aliases == [ShellAlias(name: "rm", value: "rm -i")], "應該記住 rm 的別名")
                + expect(c.output == "rm: remove regular empty file 'testfile'? ", "沒有寫 -i 也應該詢問：\(c.output.debugDescription)")
                + expect(gone == "1\n", "回答 y 之後 testfile 應該被刪除")
        },
        Exercise(6, "List all current aliases.", zh: "列出目前所有的別名。",
                 book: "alias", steps: [.run("alias")],
                 note: "「別名」拼塊：列出") { c in
            expect(c.output == "alias rm='rm -i'\n", "應該只有 rm 的別名：\(c.output)")
        },
        Exercise("7a", "Create an alias called 'city' that echoes your hometown.", zh: "建立名為 city 的別名，顯示你的家鄉。",
                 book: "alias city='echo Antwerp'", steps: [.alias("city", "echo Antwerp")]) { c in
            expect(c.session.aliases.map(\.name) == ["rm", "city"], "應該有 rm、city 兩個別名：\(c.session.aliases)")
        },
        Exercise("7b", "Use your alias to test that it works.", zh: "執行 city 看看別名有沒有效。",
                 book: "city（會顯示 Antwerp）", steps: [.run("city")],
                 note: "「別名」拼塊：執行（從目前的別名中選一個）") { c in
            expect(c.output == "Antwerp\n", "應該顯示 Antwerp：\(c.output)")
        },
        Exercise(8, "Execute set -x to display shell expansion for every command.", zh: "執行 set -x，讓 shell 在執行每個指令前顯示展開的結果。",
                 book: "set -x", steps: [.trace(true)],
                 note: "新拼塊「顯示展開」：開／關。由工作階段記住，之後每個指令都有效") { c in
            expect(c.session.trace, "set -x 應該開啟")
        },
        Exercise(9, "Test the functionality of set -x by executing your city and rm aliases.", zh: "執行 city 和 rm 的別名，看看 set -x 的效果。",
                 book: "city（顯示 + echo antwerp 再顯示 antwerp）",
                 steps: [.run("city"), .run("touch testfile"), .runWithInput("rm testfile", input: "y\n")],
                 note: "+ 開頭的行是 set -x 的追蹤，顯示別名展開後真正執行的指令（bash 改印到 stdout 的副本，才會排在結果前面）") { c in
            let city = c.results[0].output, rm = c.output
            return expect(city.hasPrefix("+ echo Antwerp\nAntwerp\n"), "city 應該先顯示 + echo Antwerp：\(city)")
                + expect(rm.contains("+ rm -i testfile\n") && rm.contains("rm: remove regular empty file 'testfile'?"), "rm 應該顯示 + rm -i testfile 並詢問：\(rm)")
        },
        Exercise(10, "Execute set +x to stop displaying shell expansion.", zh: "執行 set +x，不再顯示展開的結果。",
                 book: "set +x", steps: [.trace(false), .run("city")]) { c in
            expect(!c.session.trace && c.output == "Antwerp\n", "set +x 之後不應該有 + 開頭的追蹤：\(c.output)")
        },
        Exercise(11, "Remove your city alias.", zh: "移除 city 別名。",
                 book: "unalias city", steps: [.unalias("city"), .mayFail(.run("city"))],
                 note: "「別名」拼塊：移除。移除後再執行 city 會顯示 command not found（結束碼 127）") { c in
            expect(c.session.aliases.map(\.name) == ["rm"], "應該只剩 rm 的別名：\(c.session.aliases)")
                + expect(c.results[1].exitCode == 127 && c.output.contains("city: command not found"), "city 應該已經不存在：\(c.output)")
        },
        Exercise(12, "What is the location of the cat and the passwd commands ?", zh: "cat 和 passwd 指令在哪裡？",
                 book: "which cat（大概是 /bin/cat）; which passwd（大概是 /usr/bin/passwd）", steps: [.run("which cat passwd")],
                 note: "「指令類型」拼塊：which，一次查兩個。Debian 12 的 /bin 是 /usr/bin 的捷徑，所以 cat 顯示 /usr/bin/cat") { c in
            expect(c.output == "/usr/bin/cat\n/usr/bin/passwd\n", "\(c.output)")
        },
        Exercise(13, "Explain the difference between the following commands: echo ; /bin/echo",
                 zh: "說明 echo 和 /bin/echo 的差別。",
                 book: "（說明：echo 是 shell 內建，/bin/echo 是 /bin 裡的程式）",
                 steps: [.run("type -a echo"), .run("/bin/echo Hello")],
                 note: "「指令類型」拼塊：type -a 列出所有同名的指令（內建排第一，所以平常執行的是內建）；「輸入文字」拼塊加上「使用 /bin/echo 程式」") { c in
            expect(c.results[0].output == "echo is a shell builtin\necho is /usr/bin/echo\necho is /bin/echo\n", "\(c.results[0].output)")
                + expect(c.output == "Hello\n", "/bin/echo 也能顯示文字：\(c.output)")
        },
        Exercise(14, "Explain the difference between the following commands: echo Hello ; echo -n Hello",
                 zh: "說明 echo Hello 和 echo -n Hello 的差別。",
                 book: "（說明：-n 不輸出結尾的換行）",
                 steps: [.run("echo Hello"), .run("echo -n Hello")],
                 note: "「輸入文字」拼塊加上「不換行（-n）」") { c in
            expect(c.results[0].output == "Hello\n" && c.output == "Hello", "第二個應該沒有換行：\(c.output.debugDescription)")
        },
        Exercise(15, "Display A B C with two spaces between B and C.", zh: "顯示 A B C，B 和 C 之間有兩個空白。",
                 book: "echo \"A B  C\"", steps: [.run("echo 'A B  C'")],
                 note: "「輸入文字」拼塊本來就加引號，空白會保留") { c in
            expect(c.output == "A B  C\n", "\(c.output.debugDescription)")
        },
        Exercise(16, "Complete the following command (do not use spaces) to display exactly the following output: 4+4 =8 ; 10+14 =24",
                 zh: "（不用空白）顯示 4+4 =8 和 10+14 =24 兩行，等號要對齊。",
                 book: "echo -e \"4+4\\t=8\" ; echo -e \"10+14\\t=24\"",
                 steps: [.run("echo -e '4+4\\t=8\\n10+14\\t=24'")],
                 note: "「輸入文字」拼塊加上「解讀 \\t \\n（-e）」：用 tab 對齊。課本用兩個 echo，這裡用 \\n 一次顯示兩行") { c in
            expect(c.output == "4+4\t=8\n10+14\t=24\n", "\(c.output.debugDescription)")
        },
        Exercise(17, "Use echo to display the following exactly: ??\\\\", zh: "用 echo 顯示 ??\\\\（兩個問號、兩個反斜線）。",
                 book: "echo '??\\\\'（另有 -e、雙引號、不加引號的寫法）",
                 steps: [.run("echo '??\\\\'"), .run("printf '[%s]\\n' '??\\\\' \"??\\\\\\\\\" ??\\\\\\\\")],
                 note: "「輸入文字」拼塊加單引號，反斜線照原樣顯示。課本的其他寫法用「拆解參數」比較：雙引號與不加引號時，\\\\ 才代表一個 \\") { c in
            expect(c.results[0].output == "??\\\\\n", "\(c.results[0].output.debugDescription)")
                + expect(c.output == "[??\\\\]\n[??\\\\]\n[??\\\\]\n", "三種寫法都應該是 ??\\\\：\(c.output.debugDescription)")
        },
        Exercise(18, "Use one echo command to display three words on three lines.", zh: "用一個 echo 指令把三個字顯示在三行。",
                 book: "echo -e \"one \\ntwo \\nthree\"", steps: [.run("echo -e 'one\\ntwo\\nthree'")],
                 note: "「輸入文字」拼塊加上 -e") { c in
            expect(c.output == "one\ntwo\nthree\n", "\(c.output.debugDescription)")
        },
    ]
)
