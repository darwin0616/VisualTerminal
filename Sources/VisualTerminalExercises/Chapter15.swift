import Foundation
import VisualTerminalCore

/// linuxfun 第 15 章 shell embedding and options：15.3 practice 的 8 題（解答見 15.4）。
/// 只讀取資料、在工作階段裡改設定，不改動伺服器上的任何檔案。
public let chapter15 = Chapter(
    number: 15,
    title: "shell embedding and options",
    setup: "true",
    teardown: "true",
    exercises: [
        Exercise(1, "Find the list of shell options in the man page of bash. What is the difference between set -u and set -o nounset?",
                 zh: "在 bash 的說明文件中找出 shell 選項的清單。set -u 和 set -o nounset 有什麼不同？",
                 book: "（說明：man bash 搜尋 nounset，兩個意思相同）",
                 steps: [.run("MANPAGER=cat MANWIDTH=80 man bash | col -bx | grep -F -- nounset")],
                 note: "「說明文件」接「搜尋」。說明寫著 nounset：Same as -u，兩個完全相同") { c in
            expect(c.output.contains("nounset") && c.output.contains("Same as -u"), c.output)
        },
        Exercise(2, "Activate nounset in your shell. Test that it shows an error message when using non-existing variables.",
                 zh: "開啟 nounset，確認使用不存在的變數時會顯示錯誤。",
                 book: "set -u\nOR\nset -o nounset", steps: [.nounset(true), .mayFail(.run("echo \"$nosuchvar\""))],
                 note: "新拼塊「檢查變數（set -u）」。之後代入不存在的變數會顯示 unbound variable") { c in
            expect(c.output.contains("nosuchvar: unbound variable") && c.results.last?.exitCode != 0, "應該顯示錯誤：\(c.output)")
        },
        Exercise(3, "Deactivate nounset.", zh: "關閉 nounset。",
                 book: "set +u\nOR\nset +o nounset", steps: [.nounset(false), .run("echo \"$nosuchvar\"")],
                 note: "關閉後，不存在的變數又會代入空白") { c in
            expect(c.output == "\n", c.output)
        },
        Exercise(4, "Execute cd /var and ls in an embedded shell.", zh: "在內嵌的 shell 裡執行 cd /var 和 ls。",
                 book: "echo $(cd /var ; ls)", steps: [.line("echo $(cd /var ; ls)")],
                 note: "新的連接拼塊「內嵌 $( )」：左邊整段在子 shell 執行，輸出當成右邊指令的參數。換行會變成空白，而且目前位置不會改變") { c in
            let want = try await c.verify("ls /var").stdout.split(separator: "\n").joined(separator: " ")
            return expect(c.output == want + "\n" && want.contains("log"), "應該是一行：\(c.output)")
                + expect(c.session.cwd == c.home, "位置不應該改變：\(c.session.cwd)")
        },
        Exercise(5, "Create the variable embvar in an embedded shell and echo it. Does the variable exist in your current shell now ?",
                 zh: "在內嵌的 shell 裡建立變數 embvar 並顯示。目前的 shell 裡有這個變數嗎？",
                 book: "echo $(embvar=emb;echo $embvar) ; echo $embvar",
                 steps: [.line("echo $(embvar=emb ; echo \"$embvar\") ; echo \"$embvar\"")],
                 note: "第一行顯示 emb，第二行是空的：子 shell 裡的變數不會影響外面") { c in
            expect(c.output == "emb\n\n", c.output)
                + expect(!c.session.variables.contains { $0.name == "embvar" }, "不應該記住 embvar")
        },
        Exercise(6, "Explain what \"set -x\" does. Can this be useful ?", zh: "說明 set -x 的作用，有用嗎？",
                 book: "（說明：執行前顯示 shell 展開後的指令，方便找問題）",
                 steps: [.trace(true), .line("echo $(which passwd)"), .trace(false)],
                 note: "「顯示展開」拼塊（第 12 章）。內嵌的指令也會顯示：子 shell 執行的是 ++ 開頭，外面是 + 開頭") { c in
            expect(c.results[1].output == "++ which passwd\n+ echo /usr/bin/passwd\n/usr/bin/passwd\n", c.results[1].output)
        },
        Exercise(7, "(optional) Given the following screenshot, add exactly four characters to that command line so that the total output is FirstMiddleLast. echo First; echo Middle; echo Last",
                 zh: "（選做）在 echo First; echo Middle; echo Last 加上剛好四個字元，讓輸出變成 FirstMiddleLast。",
                 book: "echo -n First; echo -n Middle; echo Last", steps: [.line("echo -n First ; echo -n Middle ; echo Last")],
                 note: "「輸入文字」勾選「不換行（-n）」，用「然後（;）」連接") { c in
            expect(c.output == "FirstMiddleLast\n", c.output)
        },
        Exercise(8, "Display a long listing (ls -l) of the passwd command using the which command inside an embedded shell.",
                 zh: "用內嵌的 which 指令，顯示 passwd 指令的詳細資料（ls -l）。",
                 book: "ls -l $(which passwd)", steps: [.line("ls -l $(which passwd)")],
                 note: "「指令類型」which →「內嵌 $( )」→「列出目錄」-l") { c in
            expect(c.output.hasPrefix("-rwsr-xr-x 1 root root") && c.output.hasSuffix(" /usr/bin/passwd\n"), c.output)
        },
    ]
)
