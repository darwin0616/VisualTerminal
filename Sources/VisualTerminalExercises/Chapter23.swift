import Foundation
import VisualTerminalCore

private func lines(_ s: String) -> [String] { s.split(separator: "\n").map(String.init) }

private let secondScript = "#!/bin/bash\nvar33=300\nvar42=400\necho $var33 $var42"
private let commentedScript = "#!/bin/bash\n# script to test variables and sourcing\n# define two variables\nvar33=300\nvar42=400\n# output the value of these variables\necho $var33 $var42"

/// linuxfun 第 23 章 scripting introduction（練習 23.9）。第 0 題「每個 script 取不同的名字」併入第 1 題。
/// 在家目錄建立 first.bash、second.bash，結束時刪除。第 3 題需要測試伺服器有 ksh。
public let chapter23 = Chapter(
    number: 23,
    title: "scripting introduction",
    setup: "for f in first.bash second.bash; do test ! -e $f || exit 1; done",
    teardown: "rm -f first.bash second.bash",
    exercises: [
        Exercise(1, "Write a script that outputs the name of a city.", zh: "寫一個輸出城市名稱的 script。",
                 book: "echo 'echo Antwerp' > first.bash\nchmod +x first.bash\n./first.bash → Antwerp",
                 steps: [.run("echo 'echo Antwerp' > first.bash"), .run("chmod +x first.bash"), .run("./first.bash")],
                 note: "第 0 題（每個 script 取不同的名字）併在這裡。新拼塊「變更權限（chmod）」與「執行 script」") { c in
            expect(c.lines == ["Antwerp"], c.output)
        },
        Exercise(2, "Make sure the script runs in the bash shell.", zh: "讓 script 一定用 bash 執行。",
                 book: "#!/bin/bash\necho Antwerp",
                 steps: [.run("cat <<'EOF' > first.bash\n#!/bin/bash\nps -p $$ -o args=\necho Antwerp\nEOF"), .run("./first.bash")],
                 note: "多加一行 ps -p $$ -o args=，顯示實際執行 script 的 shell") { c in
            expect(c.lines == ["/bin/bash ./first.bash", "Antwerp"], c.output)
        },
        Exercise(3, "Make sure the script runs in the Korn shell.", zh: "讓 script 一定用 Korn shell 執行。",
                 book: "#!/bin/ksh\necho Antwerp",
                 steps: [.run("cat <<'EOF' > first.bash\n#!/bin/ksh\nps -p $$ -o args=\necho Antwerp\nEOF"), .run("./first.bash")],
                 note: "測試伺服器加裝 ksh。檔名是 .bash 但用 ksh 執行，課本也說這樣容易誤會") { c in
            expect(c.lines == ["/bin/ksh ./first.bash", "Antwerp"], c.output)
        },
        Exercise(4, "Create a script that defines two variables, and outputs their value.", zh: "寫一個 script，設定兩個變數並輸出它們的值；script 結束後變數就不見了。",
                 book: "#!/bin/bash\nvar33=300\nvar42=400\necho $var33 $var42",
                 steps: [.run("cat <<'EOF' > second.bash\n\(secondScript)\nEOF"), .run("chmod +x second.bash"), .run("./second.bash"), .run("echo \"[$var33 $var42]\"")]) { c in
            expect(lines(c.results[2].output) == ["300 400"] && lines(c.results[3].output) == ["[ ]"], "\(c.results.map(\.output))")
        },
        Exercise(5, "Now run the script so that it influences your current shell.", zh: "用 source 執行，讓變數留在目前的 shell。",
                 book: "source second.bash",
                 steps: [.source("source second.bash"), .run("echo \"[$var33 $var42]\"")],
                 note: "App 在 source 之前記下所有變數，結束時記住 script 新增、改變或移除的變數") { c in
            expect(lines(c.results[0].output) == ["300 400"] && lines(c.results[1].output) == ["[300 400]"], "\(c.results.map(\.output))")
        },
        Exercise(6, "Is there a shorter way to source the script ?", zh: "source 有更短的寫法：一個點。",
                 book: ". ./second.bash",
                 steps: [.variables("unset var33", names: ["var33"]), .run("echo \"[$var33 $var42]\""), .source(". ./second.bash"), .run("echo \"[$var33 $var42]\"")],
                 note: "先移除 var33，確認是點重新設定的") { c in
            expect(lines(c.results[1].output) == ["[ 400]"] && lines(c.results[2].output) == ["300 400"] && lines(c.results[3].output) == ["[300 400]"], "\(c.results.map(\.output))")
        },
        Exercise(7, "Comment your scripts so that you know what they are doing.", zh: "在 script 裡加上註解；用 bash -x 追蹤時看不到註解（23.7）。",
                 book: "#!/bin/bash\n# script to test variables and sourcing\n# define two variables\nvar33=300\nvar42=400\n# output the value of these variables\necho $var33 $var42",
                 steps: [.run("cat <<'EOF' > second.bash\n\(commentedScript)\nEOF"), .run("./second.bash"), .run("bash -x second.bash")],
                 note: "加上課本 23.7 的 bash -x：追蹤的是展開後的指令，沒有註解") { c in
            let trace = lines(c.results[2].output)
            return expect(lines(c.results[1].output) == ["300 400"], c.results[1].output)
                + expect(Set(trace) == ["+ var33=300", "+ var42=400", "+ echo 300 400", "300 400"] && trace.count == 4, "\(trace)")
        },
    ]
)
