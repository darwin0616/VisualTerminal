import Foundation
import VisualTerminalCore

private func lines(_ s: String) -> [String] { s.split(separator: "\n").map(String.init) }
private func save(_ name: String, _ script: String) -> ExerciseStep { .run("cat <<'EOF' > \(name)\n\(script)\nEOF") }

private let reverseScript = "#!/bin/bash\necho $4 $3 $2 $1"
private let existsScript = "#!/bin/bash\nif [ -f $1 ]\nthen echo $1 exists!\nelse echo $1 not found!\nfi\nif [ -f $2 ]\nthen echo $2 exists!\nelse echo $2 not found!\nfi"
private let checkScript = """
#!/bin/bash
echo -n "Enter a filename: "
read file
if [ ! -e "$file" ]
then echo "$file does not exist"; exit 1
fi
if [ ! -O "$file" ]
then echo "you do not own $file"; exit 1
fi
if [ -w "$file" ]
then echo "$file is writable"
else echo "$file is not writable, making it writable"; chmod u+w "$file"
fi
"""
private let configFile = "# configuration of check.bash\n# logging: yes or no\nlogging=yes\nlogfile=/tmp/params.log"
private let loggingScript = """
#!/bin/bash
. ./check.conf
log() { if [ "$logging" = "yes" ]; then echo "$*" >> "$logfile"; fi; }
echo -n "Enter a filename: "
read file
log "asked for a filename, got $file"
if [ ! -e "$file" ]
then echo "$file does not exist"; log "$file does not exist"; exit 1
fi
if [ ! -O "$file" ]
then echo "you do not own $file"; log "$file is not owned by $USER"; exit 1
fi
if [ -w "$file" ]
then echo "$file is writable"; log "$file is writable"
else echo "$file is not writable, making it writable"; chmod u+w "$file"; log "chmod u+w $file"
fi
"""

/// linuxfun 第 25 章 scripting parameters（練習 25.7）。第 3、4 題課本沒有解答，script 由 Claude 寫。
/// 在家目錄建立 params/（script、設定檔、測試檔都放在裡面），第 4 題的記錄檔是 /tmp/params.log；結束時刪除。
public let chapter25 = Chapter(
    number: 25,
    title: "scripting parameters",
    setup: "test ! -e params && test ! -e /tmp/params.log && mkdir params",
    teardown: "rm -rf params; rm -f /tmp/params.log",
    exercises: [
        Exercise(1, "Write a script that receives four parameters, and outputs them in reverse order.", zh: "script 收到四個參數，倒過來輸出。",
                 book: "echo $4 $3 $2 $1",
                 steps: [.cd(.path("params")), save("reverse.bash", reverseScript), .run("bash reverse.bash one two three four"), .run("bash reverse.bash one two '33 42' four")],
                 note: "「執行 script」的新欄位：參數（$1、$2…）。多試一個有空白的參數：'33 42' 是同一個參數，但 echo $3 沒加引號，輸出時看不出來") { c in
            expect(lines(c.results[2].output) == ["four three two one"] && lines(c.results[3].output) == ["four 33 42 two one"], "\(c.results.map(\.output))")
        },
        Exercise(2, "Write a script that receives two parameters (two filenames) and outputs whether those files exist.", zh: "script 收到兩個檔名，輸出它們存不存在。",
                 book: existsScript,
                 steps: [save("exists.bash", existsScript), .run("touch a.txt"), .run("bash exists.bash a.txt b.txt")]) { c in
            expect(lines(c.results[2].output) == ["a.txt exists!", "b.txt not found!"], c.results[2].output)
        },
        Exercise(3, "Write a script that asks for a filename. Verify existence of the file, then verify that you own the file, and whether it is writable. If not, then make it writable.",
                 zh: "script 詢問檔名，檢查檔案存在、是自己的、可以寫入；不能寫入時改成可以寫入。",
                 book: "（課本沒有解答）",
                 steps: [save("check.bash", checkScript), .run("chmod a-w a.txt"),
                         .runWithInput("bash check.bash", input: "a.txt\n"), .runWithInput("bash check.bash", input: "a.txt\n"),
                         .mayFail(.runWithInput("bash check.bash", input: "/etc/passwd\n")), .mayFail(.runWithInput("bash check.bash", input: "nothere\n"))],
                 note: "執行時在輸出紀錄下方輸入檔名（script 裡的 read）。依序試：不能寫入的 a.txt（改成可以寫入）、再一次（已經可以寫入）、別人的 /etc/passwd、不存在的檔案") { c in
            let r = c.results
            return expect(r[2].output.contains("a.txt is not writable, making it writable") && r[3].output.contains("a.txt is writable") && r[3].exitCode == 0, "\(r[2].output) / \(r[3].output)")
                + expect(r[4].output.contains("you do not own /etc/passwd") && r[4].exitCode == 1, r[4].output)
                + expect(r[5].output.contains("nothere does not exist") && r[5].exitCode == 1, r[5].output)
        },
        Exercise(4, "Make a configuration file for the previous script. Put a logging switch in the config file, logging means writing detailed output of everything the script does to a log file in /tmp.",
                 zh: "替上一題的 script 做設定檔，裡面有記錄開關；開啟時把每一步寫到 /tmp 的記錄檔。",
                 book: "（課本沒有解答）",
                 steps: [save("check.conf", configFile), save("check.bash", loggingScript), .run("chmod a-w a.txt"),
                         .runWithInput("bash check.bash", input: "a.txt\n"), .run("cat /tmp/params.log"),
                         .run("sed -i s/logging=yes/logging=no/ check.conf"), .runWithInput("bash check.bash", input: "a.txt\n"), .run("cat /tmp/params.log"), .cd(.parent)],
                 note: "script 用 . ./check.conf 讀設定檔（25.4）。關掉記錄用第 21 章的「修改檔案內容（sed -i）」；關掉之後再執行，記錄檔沒有增加") { c in
            let r = c.results
            let logged = ["asked for a filename, got a.txt", "chmod u+w a.txt"]
            return expect(r[3].output.contains("making it writable") && lines(r[4].output) == logged, "\(r[3].output) / \(r[4].output)")
                + expect(r[6].output.contains("a.txt is writable") && lines(r[7].output) == logged, "\(r[6].output) / \(r[7].output)")
        },
    ]
)
