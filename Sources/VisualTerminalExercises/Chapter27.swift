import Foundation
import VisualTerminalCore

private let terminal = ExerciseStep.startTerminal("tty; who am i; sleep infinity")

/// linuxfun 第 27 章 introduction to users：27.15 practice 的第 1～4、7 題（解答見 27.16）。
/// 第 5、6 題（su）與第 8 題（sudo）要輸入密碼，使用者決定先不做。不在伺服器上留下任何檔案。
public let chapter27 = Chapter(
    number: 27,
    title: "introduction to users",
    setup: "true",
    teardown: "true",
    exercises: [
        Exercise(1, "Run a command that displays only your currently logged on user name.", zh: "只顯示目前登入的帳號名稱。",
                 book: "whoami\necho $USER",
                 steps: [.run("whoami"), .run("echo \"$USER\"")],
                 note: "新拼塊「我的帳號」（whoami）；echo $USER 用「輸入文字」並展開變數") { c in
            expect(c.results[0].output == "tester\n" && c.results[1].output == "tester\n", "\(c.results[0].output) / \(c.results[1].output)")
        },
        Exercise(2, "Display a list of all logged on users.", zh: "列出所有登入中的使用者。",
                 book: "who",
                 steps: [terminal, .run("who"), .stop],
                 note: "「登入的使用者」選 who（第 19 章已有）。只有終端機裝置才算登入，所以先在第二個分頁開「終端機裝置」") { c in
            let out = c.results[1].output
            return expect(out.split(separator: "\n").contains { $0.hasPrefix("tester ") && $0.contains("pts/") }, out)
        },
        Exercise(3, "Display a list of all logged on users including the command they are running at this very moment.",
                 zh: "列出所有登入中的使用者，以及他們正在執行的指令。",
                 book: "w",
                 steps: [terminal, .run("w"), .stop],
                 note: "「登入的使用者」新增 w 選項：多了閒置時間、CPU 時間與正在執行的指令（WHAT）") { c in
            let out = c.results[1].output
            let rows = out.split(separator: "\n")
            return expect(rows.contains { $0.hasPrefix("USER") && $0.contains("WHAT") }
                          && rows.contains { $0.hasPrefix("tester ") && $0.contains("pts/") && $0.contains("sleep") }, out)
        },
        Exercise(4, "Display your user name and your unique user identification (userid).", zh: "顯示帳號名稱和使用者編號（uid）。",
                 book: "id",
                 steps: [.run("id")],
                 note: "「我的帳號」選 id") { c in
            expect(c.output.hasPrefix("uid=1000(tester) gid=1000(tester)"), c.output)
        },
        Exercise(7, "Try to create a new user account (when using your normal user account). This should fail.",
                 zh: "用一般帳號新增帳號，應該會失敗。",
                 book: "useradd valentina\n/usr/sbin/useradd valentina",
                 steps: [.mayFail(.run("/usr/sbin/useradd valentina")), .mayFail(.run("id valentina"))],
                 note: "新拼塊「新增帳號」（useradd，第 28 章會加選項）。一般帳號的 PATH 沒有 /usr/sbin（和課本一樣，直接打 useradd 會 command not found），所以拼塊用完整路徑 /usr/sbin/useradd；最後用「我的帳號」的 id 加上帳號名稱，確認 valentina 沒有被建立") { c in
            let r = c.results
            return expect(r[0].exitCode != 0 && r[0].output.contains("Permission denied"), r[0].output)
                + expect(r[1].output.contains("no such user"), r[1].output)
        },
    ]
)
