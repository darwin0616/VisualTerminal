import Foundation
import VisualTerminalCore

private let messy = "This is, yes really! , a text with ?&* too many str$ange# characters ;-)"

/// linuxfun 第 19 章 filters：19.13 practice 的 8 題（解答見 19.14）。
/// 在家目錄建立 bashusers.txt、onlineusers.txt、text、text2、DICT，結束時刪除。
public let chapter19 = Chapter(
    number: 19,
    title: "filters",
    setup: "for f in bashusers.txt onlineusers.txt text text2 DICT; do test ! -e $f || exit 1; done",
    teardown: "rm -f bashusers.txt onlineusers.txt text text2 DICT",
    exercises: [
        Exercise(1, "Put a sorted list of all bash users in bashusers.txt.", zh: "把所有使用 bash 的帳號排序後存到 bashusers.txt。",
                 book: "grep bash /etc/passwd | cut -d: -f1 | sort > bashusers.txt",
                 steps: [.run("cat /etc/passwd | grep -F -- bash | cut -d: -f1 | sort > bashusers.txt"), .run("cat bashusers.txt")],
                 note: "新拼塊「取出欄位」（cut）") { c in
            expect(c.output == "root\ntester\n", c.output)
        },
        Exercise(2, "Put a sorted list of all logged on users in onlineusers.txt.", zh: "把所有登入中的使用者排序後存到 onlineusers.txt。",
                 book: "who | cut -d' ' -f1 | sort > onlineusers.txt",
                 steps: [.startTerminal("tty; who am i; sleep infinity"), .run("who | cut -d' ' -f1 | sort > onlineusers.txt"), .run("cat onlineusers.txt"), .stop],
                 note: "新拼塊「登入的使用者」（who）。只有終端機裝置才算登入，所以先在第二個分頁開「終端機裝置」") { c in
            let users = c.results[2].output.split(separator: "\n")
            return expect(users.contains("tester") && users == users.sorted(), c.results[2].output)
        },
        Exercise(3, "Make a list of all filenames in /etc that contain the string conf in their filename.", zh: "列出 /etc 裡檔名有 conf 的檔案。",
                 book: "ls /etc | grep conf", steps: [.run("ls /etc | grep -F -- conf")]) { c in
            expect(c.lines.contains("ld.so.conf") && c.lines.allSatisfy { $0.contains("conf") }, c.output)
        },
        Exercise(4, "Make a sorted list of all files in /etc that contain the case insensitive string conf in their filename.",
                 zh: "列出 /etc 裡檔名有 conf（不分大小寫）的檔案，並排序。",
                 book: "ls /etc | grep -i conf | sort", steps: [.run("ls /etc | grep -i -F -- conf | sort")]) { c in
            expect(c.lines.contains("ld.so.conf") && c.lines.allSatisfy { $0.lowercased().contains("conf") }, c.output)
        },
        Exercise(5, "Look at the output of /sbin/ifconfig. Write a line that displays only ip address and the subnet mask.",
                 zh: "從 /sbin/ifconfig 的輸出，只顯示 IP 位址與子網路遮罩。",
                 book: "/sbin/ifconfig | head -2 | grep 'inet ' | tr -s ' ' | cut -d' ' -f3,5",
                 steps: [.run("/sbin/ifconfig"), .run("/sbin/ifconfig | head -n 2 | grep -F -- 'inet ' | tr -s ' ' | cut -d' ' -f3,5")],
                 note: "新拼塊「網路設定」（ifconfig）、「轉換字元」（tr -s）") { c in
            let ip = try await c.verify("hostname -i").stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            return expect(c.output.hasPrefix(ip + " 255.") && c.lines.count == 1, "\(c.output)（主機是 \(ip)）")
        },
        Exercise(6, "Write a line that removes all non-letters from a stream.", zh: "刪除所有不是英文字母的字元。",
                 book: "cat text | tr -d ',!$?.*&^%#@;()-'",
                 steps: [.run("echo '" + messy + "' > text"), .run("cat text | tr -d ',!$?.*&^%#@;()-'"), .run("cat text | tr -cd 'a-zA-Z \\n'")],
                 note: "課本列出要刪除的符號；「轉換字元」也可以反過來，只保留字母、空白與換行（tr -cd）") { c in
            expect(c.results[1].output == c.output && c.output.split(whereSeparator: \.isWhitespace).joined(separator: " ")
                == "This is yes really a text with too many strange characters", c.output)
        },
        Exercise(7, "Write a line that receives a text file, and outputs all words on a separate line.", zh: "讀取文字檔，每個單字顯示一行。",
                 book: "cat text2 | tr ' ' '\\n'",
                 steps: [.run("echo 'it is very cold today without the sun' > text2"), .run("cat text2 | tr ' ' '\\n'")]) { c in
            expect(c.lines == ["it", "is", "very", "cold", "today", "without", "the", "sun"], c.output)
        },
        Exercise(8, "Write a spell checker on the command line. (There may be a dictionary in /usr/share/dict/ .)", zh: "用指令做拼字檢查。",
                 book: "echo \"The zun is shining today\" > text\ncat > DICT\ncat text | tr 'A-Z ' 'a-z\\n' | sort | uniq | comm -23 - DICT",
                 steps: [.run("echo 'The zun is shining today' > text"), .run("cat <<'EOF' > DICT\nis\nshining\nsun\nthe\nEOF"),
                         .run("cat text | tr 'A-Z ' 'a-z\\n' | sort | uniq | comm -23 - DICT")],
                 note: "新拼塊「比較清單」（comm）：只列出字典裡沒有的字") { c in
            expect(c.output == "today\nzun\n", c.output)
        },
    ]
)
