import Foundation
import VisualTerminalCore

private func lines(_ s: String) -> [String] { s.split(separator: "\n").map(String.init) }
private func save(_ name: String, _ script: String) -> ExerciseStep { .run("cat <<'EOF' > \(name)\n\(script)\nEOF") }

private let forScript = "#!/bin/bash\nfor i in 3 4 5 6 7\ndo\necho Counting from 3 to 7, now at $i\ndone"
private let seqScript = "#!/bin/bash\nfor i in `seq 1 17000`\ndo\necho Counting from 1 to 17000, now at $i\ndone"
private let whileScript = "#!/bin/bash\ni=3\nwhile [ $i -le 7 ]\ndo\necho Counting from 3 to 7, now at $i\nlet i=i+1\ndone"
private let untilScript = "#!/bin/bash\ni=8\nuntil [ $i -lt 4 ]\ndo\necho Counting down from 8 to 4, now at $i\nlet i=i-1\ndone"
private let countScript = "#!/bin/bash\nlet i=0\nfor file in *.txt\ndo\nlet i++\ndone\necho \"There are $i files ending in .txt\""
private let countIfScript = "#!/bin/bash\nls *.txt > /dev/null 2>&1\nif [ $? -ne 0 ]\nthen echo \"There are 0 files ending in .txt\"\nelse\nlet i=0\nfor file in *.txt\ndo\nlet i++\ndone\necho \"There are $i files ending in .txt\"\nfi"

/// linuxfun 第 24 章 scripting loops（練習 24.7）。每一題都寫一個 script，用「輸入文字」存成檔案，再用 bash 執行。
/// 在家目錄建立 loops/（script 與 .txt 檔都放在裡面），結束時刪除。
public let chapter24 = Chapter(
    number: 24,
    title: "scripting tests and loops",
    setup: "test ! -e loops && mkdir loops",
    teardown: "rm -rf loops",
    exercises: [
        Exercise(1, "Write a script that uses a for loop to count from 3 to 7.", zh: "用 for 迴圈從 3 數到 7。",
                 book: forScript, steps: [.cd(.path("loops")), save("for.bash", forScript), .run("bash for.bash")],
                 note: "script 用「輸入文字」＋「存到檔案」寫入，用「執行 script」的「用 bash 執行」執行（不需要 chmod）") { c in
            expect(lines(c.results[2].output) == (3...7).map { "Counting from 3 to 7, now at \($0)" }, c.results[2].output)
        },
        Exercise(2, "Write a script that uses a for loop to count from 1 to 17000.", zh: "用 for 迴圈從 1 數到 17000。",
                 book: seqScript, steps: [save("seq.bash", seqScript), .run("bash seq.bash")],
                 note: "`seq 1 17000` 是內嵌的指令（第 15 章），產生 1 到 17000") { c in
            let out = lines(c.results[1].output)
            return expect(out.count == 17000 && out.first == "Counting from 1 to 17000, now at 1" && out.last == "Counting from 1 to 17000, now at 17000", "\(out.count) 行，最後一行 \(out.last ?? "")")
        },
        Exercise(3, "Write a script that uses a while loop to count from 3 to 7.", zh: "用 while 迴圈從 3 數到 7。",
                 book: whileScript, steps: [save("while.bash", whileScript), .run("bash while.bash")]) { c in
            expect(lines(c.results[1].output) == (3...7).map { "Counting from 3 to 7, now at \($0)" }, c.results[1].output)
        },
        Exercise(4, "Write a script that uses an until loop to count down from 8 to 4.", zh: "用 until 迴圈從 8 倒數到 4。",
                 book: untilScript, steps: [save("until.bash", untilScript), .run("bash until.bash")]) { c in
            expect(lines(c.results[1].output) == (4...8).reversed().map { "Counting down from 8 to 4, now at \($0)" }, c.results[1].output)
        },
        Exercise(5, "Write a script that counts the number of files ending in .txt in the current directory.", zh: "數出目前目錄有幾個 .txt 結尾的檔案；沒有 .txt 檔時結果是錯的。",
                 book: countScript,
                 steps: [save("count.bash", countScript), .run("touch a.txt b.txt c.txt"), .run("bash count.bash"), .run("rm a.txt b.txt c.txt"), .run("bash count.bash")],
                 note: "多做一次沒有 .txt 檔的情況：*.txt 沒有符合時保留原樣，所以會數成 1，第 6 題修正") { c in
            expect(lines(c.results[2].output) == ["There are 3 files ending in .txt"] && lines(c.results[4].output) == ["There are 1 files ending in .txt"], "\(c.results.map(\.output))")
        },
        Exercise(6, "Wrap an if statement around the script so it is also correct when there are zero files ending in .txt.", zh: "加上 if，沒有 .txt 檔時也正確。",
                 book: countIfScript,
                 steps: [save("count.bash", countIfScript), .run("bash count.bash"), .run("touch a.txt b.txt"), .run("bash count.bash"), .cd(.parent)],
                 note: "課本解答最後的 echo 放在 fi 後面，沒有檔案時會多印一行「There are  files」；這裡把它放進 else") { c in
            expect(lines(c.results[1].output) == ["There are 0 files ending in .txt"] && lines(c.results[3].output) == ["There are 2 files ending in .txt"], "\(c.results.map(\.output))")
        },
    ]
)
