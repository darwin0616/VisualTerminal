import Foundation
import VisualTerminalCore

/// linuxfun 第 20 章 basic Unix tools：20.11 practice 的 10 題（解答見 20.12）。
/// 課本的 /data、/backup 改用家目錄的 data、backup。在家目錄建立的檔案結束時全部刪除。
public let chapter20 = Chapter(
    number: 20,
    title: "basic Unix tools",
    setup: "for f in data backup a.txt b.txt data_odf.txt loctest.txt loctest.db one.htm two.htm one.html two.html; do test ! -e $f || exit 1; done; "
        + "mkdir -p data/sub data/dir.odf backup && touch data/a.txt data/sub/b.txt data/c.odf data/sub/d.odf data/dir.odf/inside.txt a.txt "
        + "&& touch -t 200909151200 data/sub/sept.odf && touch -t 200910151200 data/oct.odf && touch -t 200908151200 data/aug.odf && touch -t 200909151200 data/sept.txt "
        + "&& touch one.htm two.htm",
    teardown: "rm -rf data backup; rm -f a.txt b.txt data_odf.txt loctest.txt loctest.db one.htm two.htm one.html two.html",
    exercises: [
        Exercise(1, "Explain the difference between these two commands: find /data -name \"*.txt\" and find /data -name *.txt",
                 zh: "說明 find data -name \"*.txt\" 和 find data -name *.txt 的差別。",
                 book: "加引號時 shell 不處理，由 find 比對；不加引號時，目前目錄有符合的檔案就會先被 shell 展開，結果不同或語法錯誤。",
                 steps: [.run("find data -name '*.txt'"), .run("find data -name *.txt"), .run("touch b.txt"), .mayFail(.run("find data -name *.txt"))],
                 note: "新拼塊「尋找檔案」（find）。目前目錄有 a.txt 時只找得到 a.txt；再多一個 b.txt 就變成語法錯誤") { c in
            let r = c.results
            return expect(Set(r[0].output.split(separator: "\n")) == ["data/a.txt", "data/sub/b.txt", "data/dir.odf/inside.txt", "data/sept.txt"], r[0].output)
                + expect(r[1].output == "data/a.txt\n", r[1].output)
                + expect(r[3].exitCode != 0 && r[3].output.contains("b.txt"), r[3].output)
        },
        Exercise(2, "Explain the difference between these two statements: find /data -name \"*.odf\" > data_odf.txt and find /data/*.odf > data_odf.txt",
                 zh: "說明 find data -name \"*.odf\" 和 find data/*.odf 的差別。",
                 book: "第一個找出 data 與所有子目錄裡的 .odf；第二個只有 data 這一層，而且會列出名稱是 *.odf 的目錄裡面的所有檔案。檔案太多時，第二個會超過指令長度的上限。",
                 steps: [.run("find data -name '*.odf' > data_odf.txt"), .run("cat data_odf.txt"), .run("find data/*.odf > data_odf.txt"), .run("cat data_odf.txt")]) { c in
            let a = c.results[1].output.split(separator: "\n"), b = c.results[3].output.split(separator: "\n")
            return expect(a.contains("data/sub/d.odf") && !a.contains("data/dir.odf/inside.txt"), "\(a)")
                + expect(b.contains("data/dir.odf/inside.txt") && !b.contains("data/sub/d.odf"), "\(b)")
        },
        Exercise(3, "Write a find command that finds all files created after January 30th 2010.", zh: "找出 2010 年 1 月 30 日之後的檔案。",
                 book: "touch -t 201001302359 marker_date\nfind . -type f -newer marker_date\n另一種：find . -type f -newerat \"20100130 23:59:59\"",
                 steps: [.run("find data -type f -newermt '2010-01-30 23:59'")],
                 note: "直接選日期（-newermt，比較修改時間），不用先建立標記檔") { c in
            expect(Set(c.lines) == ["data/a.txt", "data/sub/b.txt", "data/c.odf", "data/sub/d.odf", "data/dir.odf/inside.txt"], c.output)
        },
        Exercise(4, "Write a find command that finds all *.odf files created in September 2009.", zh: "找出 2009 年 9 月的 *.odf 檔案。",
                 book: "touch -t 200908312359 marker_start\ntouch -t 200910010000 marker_end\nfind . -type f -name \"*.odf\" -newer marker_start ! -newer marker_end",
                 steps: [.run("touch -t 200908312359 data/marker_start"), .run("touch -t 200910010000 data/marker_end"),
                         .run("find data -type f -name '*.odf' -newer data/marker_start ! -newer data/marker_end"),
                         .run("find data -type f -name '*.odf' -newermt '2009-08-31 23:59' ! -newermt '2009-10-01 00:00'")],
                 note: "兩種都做：課本的標記檔，以及直接選日期") { c in
            expect(c.results[2].output == "data/sub/sept.odf\n" && c.output == c.results[2].output, c.results[2].output + c.output)
        },
        Exercise(5, "Count the number of *.conf files in /etc and all its subdirs.", zh: "計算 /etc 與所有子目錄裡有幾個 *.conf 檔案。",
                 book: "find /etc -type f -name '*.conf' | wc -l", steps: [.run("find /etc -type f -name '*.conf' 2> /dev/null | wc -l")],
                 note: "用「錯誤訊息」丟掉沒有權限的訊息（課本 20.1 的建議）") { c in
            let want = try await c.verify("find /etc -type f 2> /dev/null | grep -c '\\.conf$'").stdout
            return expect(c.output == want && (Int(want.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0) > 3, "\(c.output) ≠ \(want)")
        },
        Exercise(6, "Here are two commands that do the same thing: copy *.odf files to /backup/. What would be a reason to replace the first command with the second?",
                 zh: "cp -r data/*.odf backup/ 和 find data -name \"*.odf\" -exec cp {} backup/ \\; 為什麼要用第二個？",
                 book: "檔案太多時，第一個會超過指令長度的上限。",
                 steps: [.run("cp -r data/*.odf backup/"), .run("ls backup"), .run("find data -type f -name '*.odf' -exec cp {} backup/ \\;"), .run("ls backup")],
                 note: "其實不完全相同：find 也會找子目錄（多了 d.odf、sept.odf）。加上 -type f 是因為 cp 沒有 -r 不能複製目錄") { c in
            let a = c.results[1].output.split(separator: "\n")
            return expect(Set(a) == ["aug.odf", "c.odf", "dir.odf", "oct.odf"], "\(a)") + expect(Set(c.lines) == ["aug.odf", "c.odf", "d.odf", "dir.odf", "oct.odf", "sept.odf"], c.output)
        },
        Exercise(7, "Create a file called loctest.txt. Can you find this file with locate? Why not? How do you make locate find this file?",
                 zh: "建立 loctest.txt，用 locate 找得到嗎？為什麼？要怎麼讓 locate 找到？",
                 book: "找不到，因為還不在索引裡。用 updatedb 更新索引。",
                 steps: [.run("touch loctest.txt"), .mayFail(.run("locate -- loctest.txt")), .run("updatedb -l 0 -o loctest.db -U ~"), .run("locate -d loctest.db -- loctest.txt")],
                 note: "新拼塊「快速尋找」（locate）、「建立索引」（updatedb）。更新系統索引要 root，這裡建立自己的索引檔") { c in
            expect(c.results[1].output.isEmpty && c.results[1].exitCode == 1, c.results[1].output) + expect(c.output == c.home + "/loctest.txt\n", c.output)
        },
        Exercise(8, "Use find and -exec to rename all .htm files to .html.", zh: "用 find 和 -exec 把所有 .htm 改名成 .html。",
                 book: "find . -name '*.htm' -exec mv {} {}l \\;",
                 steps: [.run("find . -name '*.htm'"), .run("find . -name '*.htm' -exec mv {} {}l \\;"), .run("find . -name '*.htm*'")]) { c in
            expect(Set(c.results[0].output.split(separator: "\n")) == ["./one.htm", "./two.htm"] && Set(c.lines) == ["./one.html", "./two.html"], c.output)
        },
        Exercise(9, "Issue the date command. Now display the date in YYYY/MM/DD format.", zh: "顯示日期，再用 YYYY/MM/DD 格式顯示。",
                 book: "date +%Y/%m/%d", steps: [.run("date"), .run("date +%Y/%m/%d")], note: "新拼塊「日期時間」（date）") { c in
            expect(c.output.wholeMatch(of: /20[0-9]{2}\/[01][0-9]\/[0-3][0-9]\n/) != nil && c.results[0].output.contains(":"), c.output)
        },
        Exercise(10, "Issue the cal command. Display a calendar of 1582 and 1752. Notice anything special?", zh: "顯示月曆，再顯示 1582 年與 1752 年，有什麼特別的地方？",
                 book: "cal 1582（各國改用格里曆的時間不同）", steps: [.run("cal"), .run("cal 1582"), .run("cal 1752"), .run("cal 9 1752")],
                 note: "新拼塊「月曆」（cal）。1752 年 9 月少了 3～13 日（英國改曆）；1582 年看不出來，因為 cal 預設用英國的時間") { c in
            let days = c.output.split(whereSeparator: \.isWhitespace).compactMap { Int($0) }.filter { $0 < 32 }
            return expect(days == [1, 2] + Array(14...30), c.output) + expect(c.results[1].output.contains("1582") && c.results[2].output.contains("1752"), "年曆")
        },
    ]
)
