import Foundation
import VisualTerminalCore

/// 第 3 題要輸入的內容
let chapter10CountText = "One\nTwo\nThree\nFour\nFive\n"

/// linuxfun 第 10 章 working with file contents：10.7 practice 的 12 題（解答見 10.8）
public let chapter10 = Chapter(
    number: 10,
    title: "working with file contents",
    setup: "for f in count.txt cnt.txt catcnt.txt tailing.txt tmp.txt; do if [ -e \"$f\" ]; then echo \"家目錄已經有 $f，為了避免覆蓋，請先移走再執行練習\" >&2; exit 1; fi; done",
    teardown: "rm -f count.txt cnt.txt catcnt.txt tailing.txt tmp.txt",
    exercises: [
        Exercise(1, "Display the first 12 lines of /etc/services.", zh: "顯示 /etc/services 的前 12 行",
                 book: "head -12 /etc/services", steps: [.run("head -n 12 /etc/services")],
                 note: "「讀取檔案」要能直接取前幾行（head 檔名），不必先 cat 再接過濾；用 -n 12（課本的 -12 是舊寫法，macOS 也通用 -n）") { c in
            let want = try await c.verify("head -n 12 /etc/services").stdout
            return expect(c.output == want && c.output.filter { $0 == "\n" }.count == 12, "應該是 /etc/services 的前 12 行（含空行）")
        },
        Exercise(2, "Display the last line of /etc/passwd.", zh: "顯示 /etc/passwd 的最後一行",
                 book: "tail -1 /etc/passwd", steps: [.run("tail -n 1 /etc/passwd")]) { c in
            expect(c.lines.count == 1 && c.output.hasPrefix("tester:"), "應該只有一行 tester:…，實際：\(c.output)")
        },
        Exercise(3, "Use cat to create a file named count.txt that looks like this: One Two Three Four Five", zh: "用 cat 建立 count.txt，內容是 One～Five 五行",
                 book: "cat > count.txt  （輸入 5 行後按 Ctrl-d）",
                 steps: [.run({ let h = ShellQuote.heredoc(chapter10CountText); return "cat " + h.redirect + " > count.txt" + h.trailer }())],
                 note: "App 沒有互動輸入：拼塊「輸入文字」讓使用者先打好內容，用 here document（課本 10.3.3）送給 cat；再接「存到檔案」") { c in
            let r = try await c.verify("cd && cat count.txt").stdout
            return expect(r == chapter10CountText, "count.txt 應該是 One～Five 五行：\(r.debugDescription)")
        },
        Exercise(4, "Use cp to make a backup of this file to cnt.txt.", zh: "用 cp 把它備份成 cnt.txt",
                 book: "cp count.txt cnt.txt", steps: [.run("cp count.txt cnt.txt")]) { c in
            let r = try await c.verify("cd && cmp count.txt cnt.txt")
            return expect(r.exitCode == 0, "cnt.txt 應該和 count.txt 相同")
        },
        Exercise(5, "Use cat to make a backup of this file to catcnt.txt.", zh: "用 cat 把它備份成 catcnt.txt",
                 book: "cat count.txt > catcnt.txt", steps: [.run("cat count.txt > catcnt.txt")],
                 note: "新拼塊「存到檔案」（> 覆蓋、>> 附加）：接在任何輸出後面，寫入拼塊，執行前確認") { c in
            let r = try await c.verify("cd && cmp count.txt catcnt.txt")
            return expect(r.exitCode == 0, "catcnt.txt 應該和 count.txt 相同")
        },
        Exercise(6, "Display catcnt.txt, but with all lines in reverse order (the last line first).", zh: "倒過來顯示 catcnt.txt（最後一行在最前面）",
                 book: "tac catcnt.txt", steps: [.run("tac catcnt.txt")]) { c in
            expect(c.output == "Five\nFour\nThree\nTwo\nOne\n", "應該是 Five～One：\(c.output.debugDescription)")
        },
        Exercise(7, "Use more to display /etc/services.", zh: "用 more 顯示 /etc/services",
                 book: "more /etc/services", steps: [.run("more /etc/services")],
                 note: "沒有終端機畫面時 more 不分頁，一次輸出全部，最前面多一段 :::::: 檔名 ::::::（util-linux 的行為）。App 的輸出紀錄本身可以捲動，相當於 more／less") { c in
            let want = try await c.verify("cat /etc/services").stdout
            let header = "::::::::::::::\n/etc/services\n::::::::::::::\n"
            return expect(c.output == header + want || c.output == want, "應該輸出 /etc/services 的全部內容")
        },
        Exercise(8, "Display the readable character strings from the /usr/bin/passwd command.", zh: "顯示 /usr/bin/passwd 裡可讀的字串",
                 book: "strings /usr/bin/passwd", steps: [.run("strings /usr/bin/passwd")]) { c in
            expect(c.lines.count > 100 && c.output.contains("/etc/shadow"), "應該有很多行，並包含 /etc/shadow（實際 \(c.lines.count) 行）")
        },
        Exercise(9, "Use ls to find the biggest file in /etc.", zh: "用 ls 找出 /etc 裡最大的檔案",
                 book: "ls -lrS /etc", steps: [.run("ls -lrS /etc")],
                 note: "「列出目錄」要加排序選項：依大小（-S）、反向（-r）；最大的在最後一行") { c in
            let biggest = try await c.verify("ls -S /etc | head -1").stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            return expect(c.lines.last?.hasSuffix(" " + biggest) == true, "最後一行應該是最大的 \(biggest)：\(c.lines.last ?? "")")
        },
        Exercise(10, "Open two terminal windows… echo this is the first line > tailing.txt, then tail -f tailing.txt in the second terminal, echo This is another line >> tailing.txt, stop the tail -f with Ctrl-C.",
                 zh: "開兩個終端機：第一個寫入 tailing.txt，第二個 tail -f 持續追蹤，再附加一行，確認第二個即時顯示，最後 Ctrl-C",
                 book: "echo this is the first line > tailing.txt ; tail -f tailing.txt（第二個終端機）; echo This is another line >> tailing.txt ; Ctrl-C",
                 steps: [.run("echo " + ShellQuote.quote("this is the first line") + " > tailing.txt"), .start("tail -f tailing.txt"),
                         .run("echo " + ShellQuote.quote("This is another line") + " >> tailing.txt"), .stop],
                 note: "需要「同時執行兩條指令」：第二個終端機（或背景執行）＋停止按鈕。停止後伺服器上的 tail 也要結束") { c in
            let follow = c.results.first { if case .stop = $0.step { return true }; return false }?.output ?? ""
            // 停止後等 1 秒再檢查（不能靠之後的寫入讓 tail 因 SIGPIPE 結束）
            try await Task.sleep(for: .seconds(1))
            let left = try await c.verify("pgrep -u \"$(id -u)\" -f '^tail -f tailing.txt' || true").stdout
            return expect(follow == "this is the first line\nThis is another line\n", "tail -f 應該依序顯示兩行：\(follow.debugDescription)")
                + expect(left.isEmpty, "按停止後伺服器上的 tail -f 應該結束，還有程序：\(left)")
        },
        Exercise(11, "Use cat to create a file named tailing.txt that contains the contents of tailing.txt followed by the contents of /etc/passwd.",
                 zh: "用 cat 讓 tailing.txt 變成「原本的內容＋/etc/passwd」",
                 book: "cat /etc/passwd >> tailing.txt", steps: [.run("cat /etc/passwd >> tailing.txt")]) { c in
            let r = try await c.verify("cd && cat tailing.txt").stdout
            let passwd = try await c.verify("cat /etc/passwd").stdout
            return expect(r == "this is the first line\nThis is another line\n" + passwd, "tailing.txt 應該是原本兩行＋/etc/passwd")
        },
        Exercise(12, "Use cat to create a file named tailing.txt that contains the contents of tailing.txt preceded by the contents of /etc/passwd.",
                 zh: "用 cat 讓 tailing.txt 變成「/etc/passwd＋原本的內容」",
                 book: "mv tailing.txt tmp.txt ; cat /etc/passwd tmp.txt > tailing.txt",
                 steps: [.run("mv tailing.txt tmp.txt"), .run("cat /etc/passwd tmp.txt > tailing.txt")],
                 note: "「讀取檔案」要能放多個檔案（cat 串接）") { c in
            let r = try await c.verify("cd && cat tailing.txt").stdout
            let want = try await c.verify("cd && cat /etc/passwd tmp.txt").stdout
            return expect(r == want && r.hasPrefix("root:"), "tailing.txt 應該是 /etc/passwd 接著原本的內容")
        },
    ]
)
