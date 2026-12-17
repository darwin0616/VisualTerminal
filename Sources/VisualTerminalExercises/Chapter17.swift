import Foundation
import VisualTerminalCore

private let files: Set<String> = ["file1", "file10", "file11", "file2", "File2", "File3", "file33",
                                  "fileAB", "filea", "fileA", "fileAAA", "file(", "file 2"]

private func ls(_ number: Int, _ question: String, zh: String, book: String, _ pattern: String, _ want: Set<String>, note: String? = nil) -> Exercise {
    Exercise(number, question, zh: zh, book: book, steps: [.run("ls " + pattern)], note: note) { c in
        expect(Set(c.lines) == want && c.lines.count == want.count, "\(c.lines)")
    }
}

/// linuxfun 第 17 章 file globbing：17.7 practice 的 17 題（解答見 17.8）。
/// 在家目錄的 testdir 裡練習，結束時刪除。
public let chapter17 = Chapter(
    number: 17,
    title: "file globbing",
    setup: "test ! -e testdir",
    teardown: "rm -rf testdir",
    exercises: [
        Exercise(1, "Create a test directory and enter it.", zh: "建立測試目錄並進入。",
                 book: "mkdir testdir; cd testdir", steps: [.line("mkdir testdir ; cd testdir")]) { c in
            expect(c.session.cwd == c.home + "/testdir", c.session.cwd)
        },
        Exercise(2, "Create the following files : file1 file10 file11 file2 File2 File3 file33 fileAB filea fileA fileAAA file( file 2 (the last one has 6 characters including a space)",
                 zh: "建立 13 個檔案（最後一個 file 2 的檔名有空白）。",
                 book: "touch file1 file10 file11 file2 File2 File3\ntouch file33 fileAB filea fileA fileAAA\ntouch \"file(\"\ntouch \"file 2\"",
                 steps: [.run("touch file1 file10 file11 file2 File2 File3"), .run("touch file33 fileAB filea fileA fileAAA"),
                         .run("touch 'file('"), .run("touch 'file 2'")],
                 note: "檔名有特殊字元時，App 會自動加引號") { c in
            let made = try await c.verify("ls ~/testdir").stdout
            return expect(Set(made.split(separator: "\n").map(String.init)) == files, made)
        },
        ls(3, "List (with ls) all files starting with file", zh: "列出 file 開頭的檔案。", book: "ls file*", "file*",
           files.filter { $0.hasPrefix("file") }),
        ls(4, "List (with ls) all files starting with File", zh: "列出 File 開頭的檔案。", book: "ls File*", "File*", ["File2", "File3"]),
        ls(5, "List (with ls) all files starting with file and ending in a number.", zh: "列出 file 開頭、數字結尾的檔案。",
           book: "ls file*[0-9]", "file*[0-9]", ["file1", "file10", "file11", "file2", "file33", "file 2"],
           note: "新功能：[ ] 萬用字元"),
        ls(6, "List (with ls) all files starting with file and ending with a letter", zh: "列出 file 開頭、英文字母結尾的檔案。",
           book: "ls file*[a-z]", "file*[a-zA-Z]", ["filea", "fileA", "fileAB", "fileAAA"],
           note: "課本的 [a-z] 在現在的 bash 只包含小寫，只會列出 filea"),
        ls(7, "List (with ls) all files starting with File and having a digit as fifth character.", zh: "列出 File 開頭、第五個字元是數字的檔案。",
           book: "ls File[0-9]*", "File[0-9]*", ["File2", "File3"]),
        ls(8, "List (with ls) all files starting with File and having a digit as fifth character and nothing else.",
           zh: "列出 File 開頭、第五個字元是數字、後面沒有其他字元的檔案。", book: "ls File[0-9]", "File[0-9]", ["File2", "File3"]),
        ls(9, "List (with ls) all files starting with a letter and ending in a number.", zh: "列出英文字母開頭、數字結尾的檔案。",
           book: "ls [a-z]*[0-9]", "[a-zA-Z]*[0-9]", ["file1", "file10", "file11", "file2", "file33", "file 2", "File2", "File3"],
           note: "和第 6 題相同，課本的 [a-z] 會漏掉 File2、File3"),
        ls(10, "List (with ls) all files that have exactly five characters.", zh: "列出檔名剛好五個字元的檔案。",
           book: "ls ?????", "?????", files.filter { $0.count == 5 }),
        ls(11, "List (with ls) all files that start with f or F and end with 3 or A.", zh: "列出 f 或 F 開頭、3 或 A 結尾的檔案。",
           book: "ls [fF]*[3A]", "[fF]*[3A]", ["File3", "file33", "fileA", "fileAAA"]),
        ls(12, "List (with ls) all files that start with f have i or R as second character and end in a number.",
           zh: "列出 f 開頭、第二個字元是 i 或 R、數字結尾的檔案。", book: "ls f[iR]*[0-9]", "f[iR]*[0-9]",
           ["file1", "file10", "file11", "file2", "file33", "file 2"]),
        ls(13, "List all files that do not start with the letter F.", zh: "列出不是 F 開頭的檔案。", book: "ls [!F]*", "[!F]*",
           files.filter { !$0.hasPrefix("F") }),
        Exercise(14, "Copy the value of $LANG to $MyLANG.", zh: "把 $LANG 的值複製到 $MyLANG。", book: "MyLANG=$LANG",
                 steps: [.variables("LANG=C.UTF-8", names: ["LANG"]), .variables("MyLANG=\"$LANG\"", names: ["MyLANG"]), .run("echo \"$MyLANG\"")],
                 note: "測試伺服器沒有設定 LANG，所以先設定一個值") { c in
            expect(c.output == "C.UTF-8\n", c.output)
        },
        Exercise(15, "Show the influence of $LANG in listing A-Z or a-z ranges.", zh: "看看 $LANG 對 A-Z、a-z 範圍的影響。",
                 book: "see example in book",
                 steps: [.run("ls [A-Z]*"), .run("ls [a-z]*"), .variables("LANG=C", names: ["LANG"]), .run("ls [A-Z]*"), .run("ls [a-z]*")],
                 note: "課本的年代 [A-Z] 可能包含小寫；現在的 bash（5.0 起預設 globasciiranges）不受 LANG 影響，前後結果相同。測試伺服器也只有 C 系列的語系") { c in
            let o = c.results.map { Set($0.output.split(separator: "\n").map(String.init)) }
            return expect(o[0] == ["File2", "File3"] && o[1] == files.subtracting(o[0]) && o[3] == o[0] && o[4] == o[1], "\(o)")
        },
        Exercise(16, "You receive information that one of your servers was cracked, the cracker probably replaced the ls command. You know that the echo command is safe to use. Can echo replace ls ? How can you list the files in the current directory with echo ?",
                 zh: "ls 可能被駭客換掉了，怎麼用 echo 列出目前目錄的檔案？", book: "echo *", steps: [.run("echo *")],
                 note: "「輸入文字」的新選項：展開檔名") { c in
            expect(c.lines.count == 1 && files.allSatisfy(c.output.contains) && c.output.count == files.map(\.count).reduce(0, +) + files.count, c.output)
        },
        Exercise(17, "Is there another command besides cd to change directories ?", zh: "除了 cd，還有其他切換目錄的指令嗎？",
                 book: "pushd popd", steps: [.pushd("/etc"), .popd]) { c in
            expect(c.results[0].cwdAfter == "/etc" && c.session.cwd == c.home + "/testdir", "\(c.results.map(\.cwdAfter))")
        },
    ]
)
