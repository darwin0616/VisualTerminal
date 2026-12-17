import Foundation
import VisualTerminalCore

/// linuxfun 第 14 章 shell variables：14.13 practice（解答見 14.14）。課本有兩個第 6 題，這裡標成 6a、6b，共 11 題。
/// 只在工作階段裡設定變數，不改動伺服器上的任何檔案。
public let chapter14 = Chapter(
    number: 14,
    title: "shell variables",
    setup: "true",
    teardown: "true",
    exercises: [
        Exercise(1, "Use echo to display Hello followed by your username. (use a bash variable!)",
                 zh: "用 echo 顯示 Hello 加上你的使用者名稱（要用 bash 變數）。",
                 book: "echo Hello $USER", steps: [.run("echo \"Hello $USER\"")],
                 note: "「輸入文字」拼塊開啟「代入變數」：改用雙引號，$USER 會換成值；沒開啟時是單引號，照原樣顯示 $USER") { c in
            let me = try await c.verify("id -un").stdout
            return expect(c.output == "Hello " + me && me == "tester\n", c.output)
        },
        Exercise(2, "Create a variable answer with a value of 42.", zh: "建立變數 answer，值是 42。",
                 book: "answer=42", steps: [.variables("answer=42", names: ["answer"]), .run("echo \"$answer\"")],
                 note: "新拼塊「變數」：設定。App 會記住，之後的指令都看得到（這裡用 echo 確認）") { c in
            expect(c.results[0].output.isEmpty && c.output == "42\n", c.output)
                + expect(c.session.variables == [ShellVariable(name: "answer", value: "42")], "\(c.session.variables)")
        },
        Exercise(3, "Copy the value of $LANG to $MyLANG.", zh: "把 $LANG 的值複製到 $MyLANG。",
                 book: "MyLANG=$LANG",
                 steps: [.variables("export LANG=C.UTF-8", names: ["LANG"]), .variables("MyLANG=\"$LANG\"", names: ["MyLANG"]), .run("echo \"$MyLANG\"")],
                 note: "測試伺服器沒有設定 LANG，所以先設定。值開啟「代入變數」，由 shell 代入") { c in
            expect(c.output == "C.UTF-8\n", c.output)
                + expect(c.session.variables.last == ShellVariable(name: "MyLANG", value: "C.UTF-8"), "\(c.session.variables)")
        },
        Exercise(4, "List all current shell variables.", zh: "列出目前所有的 shell 變數。",
                 book: "set\nset|more on Ubuntu/Debian", steps: [.run("set")],
                 note: "新拼塊「變數清單」：全部（set）。輸出紀錄可以捲動，不需要 | more") { c in
            expect(["answer=42", "MyLANG=C.UTF-8", "LANG=C.UTF-8", "USER=tester"].allSatisfy(c.lines.contains), "應該有 answer、MyLANG、LANG、USER：\(c.output.prefix(300))")
                + expect(!c.output.contains("EXECUTION_STRING"), "不應該出現 App 準備用的指令")
        },
        Exercise(5, "List all exported shell variables.", zh: "列出所有已匯出的變數。",
                 book: "env\nexport\ndeclare -x", steps: [.run("env")],
                 note: "「變數清單」：已匯出（env）") { c in
            expect(c.lines.contains("LANG=C.UTF-8") && c.lines.contains("USER=tester") && !c.output.contains("MyLANG") && !c.output.contains("answer"), c.output)
        },
        Exercise("6a", "Do the env and set commands display your variable ?", zh: "env 和 set 會顯示你的變數嗎？",
                 book: "env | more\nset | more", steps: [.run("env | grep -F -- answer | wc -l"), .run("set | grep -F -- answer=")],
                 note: "「變數清單」後面接「搜尋」。env 沒有（0 行，因為 answer 沒有匯出），set 有") { c in
            expect(c.results[0].output.trimmingCharacters(in: .whitespacesAndNewlines) == "0", "env 不應該有 answer：\(c.results[0].output)")
                + expect(c.output == "answer=42\n", "set 應該有 answer：\(c.output)")
        },
        Exercise("6b", "Destroy your answer variable.", zh: "移除變數 answer。",
                 book: "unset answer", steps: [.variables("unset answer", names: ["answer"]), .run("echo \"[$answer]\"")],
                 note: "「變數」拼塊：移除。不存在的變數會代入空白") { c in
            expect(c.output == "[]\n" && !c.session.variables.contains { $0.name == "answer" }, c.output)
        },
        Exercise(7, "Create two variables, and export one of them.", zh: "建立兩個變數，匯出其中一個。",
                 book: "var1=1; export var2=2", steps: [.variables("var1=1 ; export var2=2", names: ["var1", "var2"])],
                 note: "兩個「變數」拼塊用「然後（;）」連接，第二個勾選匯出") { c in
            expect(c.session.variables.suffix(2) == [.init(name: "var1", value: "1"), .init(name: "var2", value: "2", exported: true)], "\(c.session.variables)")
        },
        Exercise(8, "Display the exported variable in an interactive child shell.", zh: "在互動的子 shell 裡顯示匯出的變數。",
                 book: "bash\necho $var2", steps: [.runWithInput("bash", input: "echo \"var1=$var1 var2=$var2\"\n")],
                 note: "新拼塊「子 shell（bash）」：執行後在輸入欄打指令，「結束輸入」離開。沒有匯出的 var1 是空的") { c in
            expect(c.output == "var1= var2=2\n", c.output)
        },
        Exercise(9, "Create a variable, give it the value 'Dumb', create another variable with value 'do'. Use echo and the two variables to echo Dumbledore.",
                 zh: "建立值為 Dumb 和 do 的兩個變數，用它們顯示 Dumbledore。",
                 book: "varx=Dumb; vary=do\necho ${varx}le${vary}re",
                 steps: [.variables("varx=Dumb ; vary=do", names: ["varx", "vary"]), .run("echo \"${varx}le${vary}re\"")],
                 note: "變數後面直接接文字時要用 ${ }，否則會變成找 $varxle") { c in
            expect(c.output == "Dumbledore\n", c.output)
        },
        Exercise(10, "Find the list of backslash escaped characters in the manual of bash. Add the time to your PS1 prompt.",
                 zh: "在 bash 的說明文件中找出反斜線跳脫字元的清單，並在 PS1 提示字元加上時間。",
                 book: "PS1='\\t \\u@\\h \\W$ '",
                 steps: [.run("MANPAGER=cat MANWIDTH=80 man bash | col -bx | grep -F -- 'the current time in 24-hour HH:MM:SS format'"),
                         .variables("PS1='\\t \\u@\\h \\W$ '", names: ["PS1"])],
                 note: "設定 PS1 之後，輸出紀錄的提示字元會跟著改（由 bash 自己展開）。\\t 是時間、\\u 使用者、\\h 主機、\\W 目前目錄") { c in
            let prompt = await c.session.promptRequest()?() ?? ""
            return expect(c.results[0].output.contains("\\t"), "說明文件應該有 \\t：\(c.results[0].output)")
                + expect(prompt.range(of: "^[0-9]{2}:[0-9]{2}:[0-9]{2} tester@[^ ]+ ~\\$ $", options: .regularExpression) != nil, "提示字元：\(prompt)")
        },
    ]
)
