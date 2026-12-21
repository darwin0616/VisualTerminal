import Foundation
import VisualTerminalCore

private func lines(_ s: String) -> [String] { s.split(separator: "\n").map(String.init) }

/// linuxfun 第 21 章 regular expressions。這一章沒有練習題，所以把 21.2～21.5 的例子分成 11 題，比對課本的輸出。
/// 在家目錄建立 names、list、list2、text、today、ren/、hist/，結束時刪除。
public let chapter21 = Chapter(
    number: 21,
    title: "regular expressions",
    setup: "for f in names list list2 text today ren hist; do test ! -e $f || exit 1; done; "
        + "printf 'Tania\\nLaura\\nValentina\\n' > names && printf 'Tania\\nLaura\\n' > list && printf 'll\\nlol\\nlool\\nloool\\n' > list2 "
        + "&& printf 'The governer is governing.\\nThe winter is over.\\nCan you get over there?\\n' > text "
        + "&& mkdir -p ren/abc ren/backup && touch ren/abc.conf ren/allfiles.TXT ren/bllfiles.TXT ren/cllfiles.TXT ren/temp.TXT ren/tennis.TXT ren/tennis2.TXT",
    teardown: "rm -rf ren hist; rm -f names list list2 text today",
    exercises: [
        Exercise(1, "21.2.1–21.2.2 print lines matching a pattern; concatenating characters", zh: "搜尋一個字元、兩個連在一起的字元。",
                 book: "grep u names → Laura\ngrep e names → Valentina\ngrep i names → Tania Valentina\ngrep a names → 全部\ngrep ia names → Tania\ngrep in names → Valentina",
                 steps: ["u", "e", "i", "a", "ia", "in"].map { .run("cat names | grep -F -- " + $0) },
                 note: "搜尋拼塊是過濾，前面接「讀取檔案」；課本分大小寫，所以關掉「不分大小寫」") { c in
            let r = c.results.map { lines($0.output) }
            return expect(r == [["Laura"], ["Valentina"], ["Tania", "Valentina"], ["Tania", "Laura", "Valentina"], ["Tania"], ["Valentina"]], "\(r)")
        },
        Exercise(2, "21.2.3 one or the other", zh: "其中一個（|）：ERE 直接用，BRE 要寫成 \\|。",
                 book: "grep -E 'i|a' list → Tania Laura\ngrep -G 'i|a' list → （沒有）\ngrep -G 'i\\|a' list → Tania Laura",
                 steps: [.run("cat list | grep -E -- 'i|a'"), .mayFail(.run("cat list | grep -G -- 'i|a'")), .run("cat list | grep -G -- 'i\\|a'")],
                 note: "新選項：正規表示式的種類（-G、-E、-P）") { c in
            let r = c.results
            return expect(lines(r[0].output) == ["Tania", "Laura"] && r[1].output.isEmpty && r[1].exitCode == 1 && lines(r[2].output) == ["Tania", "Laura"], "\(r.map(\.output))")
        },
        Exercise(3, "21.2.4 one or more", zh: "* 是零個以上、+ 是一個以上。", book: "grep -E 'o*' list2\ngrep -E 'o+' list2",
                 steps: [.run("cat list2 | grep -E -- 'o*'"), .run("cat list2 | grep -E -- o+")]) { c in
            expect(lines(c.results[0].output) == ["ll", "lol", "lool", "loool"] && c.lines == ["lol", "lool", "loool"], c.output)
        },
        Exercise(4, "21.2.5–21.2.6, 21.2.9 match the end and the start of a string", zh: "$ 是行尾、^ 是行首（加引號，避免 shell 處理 $）。",
                 book: "grep a$ names → Tania Laura Valentina\ngrep r$ names → Fleur Floor\ngrep ^Val names → Valentina\ngrep ^F names → Fleur Floor",
                 steps: [.run("cat <<'EOF' > names\nTania\nLaura\nValentina\nFleur\nFloor\nEOF")] + ["a$", "r$", "^Val", "^F"].map { .run("cat names | grep -G -- '\($0)'") }) { c in
            let r = c.results.dropFirst().map { lines($0.output) }
            return expect(r == [["Tania", "Laura", "Valentina"], ["Fleur", "Floor"], ["Valentina"], ["Fleur", "Floor"]], "\(r)")
        },
        Exercise(5, "21.2.7 separating words", zh: "\\b 是單字的邊界；grep -w 只找完整的單字。",
                 book: "grep over text → 3 行\ngrep '\\bover\\b' text → 2 行\ngrep -w over text → 2 行",
                 steps: [.run("cat text | grep -F -- over"), .run("cat text | grep -G -- '\\bover\\b'"), .run("cat text | grep -w -F -- over")],
                 note: "新選項：整個單字（-w）") { c in
            let two = ["The winter is over.", "Can you get over there?"]
            return expect(lines(c.results[0].output).count == 3 && lines(c.results[1].output) == two && c.lines == two, c.output)
        },
        Exercise(6, "21.3.3 well known syntax", zh: "rename 's/字串/新字串/' 只換第一個。",
                 book: "rename 's/TXT/text/' *\nrename 's/text/txt/' *.text\ntouch atxt.txt\nrename 's/txt/problem/' atxt.txt",
                 steps: [.cd(.path("ren")), .run("rename s/TXT/text/ *"), .run("rename s/text/txt/ *.text"), .run("ls"),
                         .run("touch atxt.txt"), .run("rename s/txt/problem/ atxt.txt"), .run("ls")]) { c in
            let a = lines(c.results[3].output), b = lines(c.output)
            return expect(a == ["abc", "abc.conf", "allfiles.txt", "backup", "bllfiles.txt", "cllfiles.txt", "temp.txt", "tennis.txt", "tennis2.txt"], "\(a)")
                + expect(b.contains("aproblem.txt") && !b.contains("atxt.txt"), "\(b)")
        },
        Exercise(7, "21.3.4–21.3.6 global replace, case insensitive replace, renaming extensions", zh: "g 全部換、i 不分大小寫、$ 只換結尾；-n 只顯示不改名。",
                 book: "rename -n 's/TXT/txt/g' aTXT.TXT\nrename 's/.text/.txt/i' *\nrename 's/.txt$/.TXT/' *.txt",
                 steps: [.run("touch aTXT.TXT"), .run("rename -n s/TXT/txt/g aTXT.TXT"), .run("touch file1.text file2.TEXT file3.txt"),
                         .run("rename s/.text/.txt/i *"), .run("touch really.txt.txt"), .run("rename 's/.txt$/.TXT/' *.txt"), .run("ls *.TXT"), .cd(.parent)],
                 note: "新選項：正規表示式、全部（g）、不分大小寫（i）、只預覽（-n）。File::Rename 2.01 預覽的格式是 rename(舊, 新)") { c in
            let r = c.results, t = lines(r[6].output)
            return expect(r[1].output.contains("aTXT.TXT") && r[1].output.contains("atxt.txt"), r[1].output)
                + expect(t.contains("file1.TXT") && t.contains("file2.TXT") && t.contains("really.txt.TXT") && t.contains("aTXT.TXT") && !t.contains("file3.txt"), "\(t)")
        },
        Exercise(8, "21.4.1–21.4.2 stream editor, interactive editor", zh: "sed 取代資料流裡的字串；sed -i 直接修改檔案。",
                 book: "echo Sunday | sed 's/Sun/Mon/'\necho Sunday | sed 's:Sun:Mon:'\nsed -i 's/Sun/Mon/' today",
                 steps: [.run("echo Sunday | sed s/Sun/Mon/"), .run("echo Sunday > today"), .run("sed -i s/Sun/Mon/ today"), .run("cat today")],
                 note: "新拼塊「修改檔案內容」（sed -i）。分隔字元由 App 自動選（內容有 / 時改用 |），所以不示範 s:Sun:Mon:") { c in
            expect(c.results[0].output == "Monday\n" && c.output == "Monday\n", c.output)
        },
        Exercise(9, "21.4.3–21.4.6 back referencing, a dot for any character, multiple back referencing", zh: "& 是找到的字串、\\(\\) 分組後用 \\1 引用、. 是任何字元。",
                 book: "sed 's/Sun/&&/' → SunSunday\nsed 's/day/&&/' → Sundayday\nsed 's_\\(Sun\\)_\\1ny_' → Sunnyday\nsed 's_\\(Sun\\)_\\1ny \\1_' → Sunny Sunday\n"
                    + "sed 's/....-..-../YYYY-MM-DD/'\nsed 's/\\(....\\)-\\(..\\)-\\(..\\)/\\1+\\2+\\3/' → 2014+04+01\n… /\\3:\\2:\\1/ → 01:04:2014",
                 steps: [.run("echo Sunday | sed 's/Sun/&&/'"), .run("echo Sunday | sed 's/day/&&/'"), .run("echo Sunday | sed 's/\\(Sun\\)/\\1ny/'"),
                         .run("echo Sunday | sed 's/\\(Sun\\)/\\1ny \\1/'"), .run("echo 2014-04-01 | sed s/....-..-../YYYY-MM-DD/"), .run("echo abcd-ef-gh | sed s/....-..-../YYYY-MM-DD/"),
                         .run("echo 2014-04-01 | sed 's/\\(....\\)-\\(..\\)-\\(..\\)/\\1+\\2+\\3/'"), .run("echo 2014-04-01 | sed 's/\\(....\\)-\\(..\\)-\\(..\\)/\\3:\\2:\\1/'")],
                 note: "取代拼塊的新選項：使用正規表示式（基本 BRE）") { c in
            let r = c.results.map(\.output)
            return expect(r == ["SunSunday\n", "Sundayday\n", "Sunnyday\n", "Sunny Sunday\n", "YYYY-MM-DD\n", "YYYY-MM-DD\n", "2014+04+01\n", "01:04:2014\n"], "\(r)")
        },
        Exercise(10, "21.4.7–21.4.10 white space, optional occurrence, exactly n times, between n and m times", zh: "\\s 空白、? 可有可無、{3} 剛好 3 次、{2,3} 2 到 3 次。",
                 book: "echo -e 'today\\tis\\twarm' | sed 's_\\s_ _g'\ngrep -E 'ooo?' list2\nsed 's/ooo\\?/A/'\ngrep -E 'o{3}' list2\nsed 's/o\\{3\\}/A/'\ngrep -E 'o{2,3}' list2\ngrep 'o\\{2,3\\}' list2\nsed 's/o\\{2,3\\}/A/'",
                 steps: [.run("echo -e 'today\\tis\\twarm' | sed 's/\\s/ /g'"), .run("cat list2 | grep -E -- 'ooo?'"), .run("cat list2 | sed 's/ooo\\?/A/'"),
                         .run("cat list2 | grep -E -- 'o{3}'"), .run("cat list2 | sed 's/o\\{3\\}/A/'"), .run("cat list2 | grep -E -- 'o{2,3}'"),
                         .run("cat list2 | grep -G -- 'o\\{2,3\\}'"), .run("cat list2 | sed 's/o\\{2,3\\}/A/'")]) { c in
            let r = c.results.map { lines($0.output) }
            return expect(r == [["today is warm"], ["lool", "loool"], ["ll", "lol", "lAl", "lAl"], ["loool"], ["ll", "lol", "lool", "lAl"],
                                ["lool", "loool"], ["lool", "loool"], ["ll", "lol", "lAl", "lAl"]], "\(r)")
        },
        Exercise(11, "21.5 bash history", zh: "重複執行時取代文字：!l:s/1/3。",
                 book: "mkdir hist; cd hist/; touch file1 file2 file3\nls -l file1\n!l\n!l:s/1/3\n!2092\n!2092:s/1/2",
                 steps: [.run("mkdir hist"), .cd(.path("hist")), .run("touch file1 file2 file3"), .run("ls -l file1"), .again(.prefix("l")),
                         .again(.substitute(.prefix("l"), "1", "3")), .again(.substitute(.last, "3", "2")), .cd(.parent)],
                 note: "「重複執行」的新選項：取代文字。課本第二個例子用編號 !2092:s/1/2，這裡改成 !!:s/3/2（編號會隨前面的操作改變）") { c in
            let r = c.results
            return expect(r[4].output.hasSuffix(" file1\n") && r[5].output.hasSuffix(" file3\n") && r[6].output.hasSuffix(" file2\n"), "\(r.map(\.output))")
        },
    ]
)
