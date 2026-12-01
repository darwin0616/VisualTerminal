import Foundation
import VisualTerminalCore

/// linuxfun 第 8 章 working with directories：8.8 practice 的 18 題（解答見 8.9）
public let chapter08 = Chapter(
    number: 8,
    title: "working with directories",
    // 課本的家目錄裡有 summer.txt 等檔案；容器的新帳號家目錄只有隱藏檔，先放一個一般檔案讓第 11、12 題看得出差別
    // 不刪除任何既有檔案：家目錄已有同名的檔案或目錄就停止，請使用者自己處理
    setup: "for f in testdir newdir dir1 summer.txt; do if [ -e \"$f\" ]; then echo \"家目錄已經有 $f，為了避免覆蓋，請先移走再執行練習\" >&2; exit 1; fi; done; touch summer.txt",
    // 只刪練習建立的東西：rmdir 只能刪空目錄，裡面若有使用者的檔案就不會被刪掉
    teardown: "rmdir dir1/dir2/dir3 dir1/dir2 dir1 newdir testdir 2>/dev/null; rm -f summer.txt",
    exercises: [
        Exercise(1, "Display your current directory.", zh: "顯示目前所在的目錄",
                 book: "pwd", steps: [.run("pwd")]) { c in
            expect(c.output == c.home + "\n", "pwd 應該是家目錄 \(c.home)，實際：\(c.output.debugDescription)")
        },
        Exercise(2, "Change to the /etc directory.", zh: "切換到 /etc",
                 book: "cd /etc", steps: [.cd(.path("/etc"))]) { c in
            expect(c.session.cwd == "/etc", "目前位置應該是 /etc，實際：\(c.session.cwd)")
        },
        Exercise(3, "Now change to your home directory using only three key presses.", zh: "只按三個鍵回到家目錄",
                 book: "cd (and the enter key)", steps: [.cd(.home)],
                 note: "拼塊版：「切換目錄」的「家目錄」快捷，一次點擊") { c in
            expect(c.session.cwd == c.home, "目前位置應該是家目錄，實際：\(c.session.cwd)")
        },
        Exercise(4, "Change to the /boot/grub directory using only eleven key presses.", zh: "只按 11 個鍵切換到 /boot/grub",
                 book: "cd /boot/grub (use the tab key)", steps: [.cd(.path("/boot/grub"))],
                 note: "課本考的是 Tab 自動完成；拼塊版之後用「路徑瀏覽／自動完成」取代，這裡只驗證切換結果") { c in
            expect(c.session.cwd == "/boot/grub", "目前位置應該是 /boot/grub，實際：\(c.session.cwd)")
        },
        Exercise(5, "Go to the parent directory of the current directory.", zh: "回到上一層目錄",
                 book: "cd ..", steps: [.cd(.parent)]) { c in
            expect(c.session.cwd == "/boot", "目前位置應該是 /boot，實際：\(c.session.cwd)")
        },
        Exercise(6, "Go to the root directory.", zh: "切換到根目錄",
                 book: "cd /", steps: [.cd(.root)]) { c in
            expect(c.session.cwd == "/", "目前位置應該是 /，實際：\(c.session.cwd)")
        },
        Exercise(7, "List the contents of the root directory.", zh: "列出根目錄的內容",
                 book: "ls", steps: [.run("ls")]) { c in
            let want = try await c.verify("ls /").stdout
            return expect(["boot", "etc", "home", "usr"].allSatisfy(c.lines.contains), "應該看到 boot、etc、home、usr：\(c.lines)")
                + expect(c.output == want, "應該和 ls / 相同")
        },
        Exercise(8, "List a long listing of the root directory.", zh: "用詳細格式列出根目錄",
                 book: "ls -l", steps: [.run("ls -l")]) { c in
            expect(c.lines.first?.hasPrefix("total ") == true, "第一行應該是 total …")
                + expect(c.lines.contains { $0.hasPrefix("d") && $0.hasSuffix(" etc") }, "應該有 etc 的目錄詳細資料（d 開頭）")
        },
        Exercise(9, "Stay where you are, and list the contents of /etc.", zh: "留在原地，列出 /etc 的內容",
                 book: "ls /etc", steps: [.run("ls /etc")]) { c in
            expect(c.lines.contains("passwd") && c.lines.contains("hostname"), "應該看到 passwd、hostname")
                + expect(c.session.cwd == "/", "目前位置應該仍是 /，實際：\(c.session.cwd)")
        },
        Exercise(10, "Stay where you are, and list the contents of /bin and /sbin.", zh: "留在原地，列出 /bin 和 /sbin",
                 book: "ls /bin /sbin", steps: [.run("ls /bin /sbin")],
                 note: "拼塊要能放多個路徑") { c in
            expect(c.lines.contains("/bin:") && c.lines.contains("/sbin:"), "應該分成 /bin: 與 /sbin: 兩段")
                + expect(c.lines.contains("bash") && c.lines.contains("sshd"), "應該看到 bash（/bin）與 sshd（/sbin）")
                + expect(c.session.cwd == "/", "目前位置應該仍是 /")
        },
        Exercise(11, "Stay where you are, and list the contents of ~.", zh: "留在原地，列出 ~ 的內容",
                 book: "ls ~", steps: [.run("ls " + ShellQuote.path("~"))],
                 note: "~ 不能加引號，否則不會展開成家目錄（ShellQuote.path）") { c in
            expect(c.lines == ["summer.txt"], "應該只看到 summer.txt（隱藏檔不顯示），實際：\(c.lines)")
        },
        Exercise(12, "List all the files (including hidden files) in your home directory.", zh: "列出家目錄的所有檔案（含隱藏檔）",
                 book: "ls -al ~", steps: [.run("ls -al " + ShellQuote.path("~"))]) { c in
            let names = c.lines.compactMap { $0.split(separator: " ").last.map(String.init) }
            return expect([".", "..", ".bashrc", ".profile", "summer.txt"].allSatisfy(names.contains),
                          "應該看到 . .. .bashrc .profile summer.txt，實際：\(names)")
        },
        Exercise(13, "List the files in /boot in a human readable format.", zh: "用易讀的大小列出 /boot",
                 book: "ls -lh /boot", steps: [.run("ls -lh /boot")]) { c in
            expect(c.output.contains(" 30M ") && c.output.contains(" 2.3M ") && c.lines.contains { $0.hasSuffix(" grub") },
                   "應該看到 30M、2.3M 的大小與 grub 目錄")
        },
        Exercise(14, "Create a directory testdir in your home directory.", zh: "在家目錄建立 testdir",
                 book: "mkdir ~/testdir", steps: [.run("mkdir " + ShellQuote.path("~/testdir"))]) { c in
            let r = try await c.verify("test -d \(c.home)/testdir")
            return expect(r.exitCode == 0, "\(c.home)/testdir 應該存在")
        },
        Exercise(15, "Change to the /etc directory, stay here and create a directory newdir in your home directory.",
                 zh: "切換到 /etc，留在這裡，在家目錄建立 newdir",
                 book: "cd /etc ; mkdir ~/newdir",
                 steps: [.cd(.path("/etc")), .run("mkdir " + ShellQuote.path("~/newdir"))],
                 note: "兩個拼塊依序執行：切換目錄 → 建立目錄") { c in
            let r = try await c.verify("test -d \(c.home)/newdir")
            return expect(c.session.cwd == "/etc", "目前位置應該是 /etc") + expect(r.exitCode == 0, "~/newdir 應該存在")
        },
        Exercise(16, "Create in one command the directories ~/dir1/dir2/dir3.", zh: "一個指令建立 ~/dir1/dir2/dir3",
                 book: "mkdir -p ~/dir1/dir2/dir3", steps: [.run("mkdir -p " + ShellQuote.path("~/dir1/dir2/dir3"))]) { c in
            let r = try await c.verify("test -d \(c.home)/dir1/dir2/dir3")
            return expect(r.exitCode == 0, "~/dir1/dir2/dir3 應該存在")
        },
        Exercise(17, "Remove the directory testdir.", zh: "刪除 testdir",
                 book: "rmdir testdir", steps: [.run("rmdir " + ShellQuote.path("~/testdir"))],
                 note: "課本解答 rmdir testdir 假設人在家目錄，但照順序做完第 15 題後人在 /etc，會出現 No such file or directory；這裡用 ~/testdir") { c in
            let r = try await c.verify("test -e \(c.home)/testdir")
            return expect(r.exitCode != 0, "~/testdir 應該已被刪除")
        },
        Exercise(18, "Use and understand pushd and popd. Use the man page of bash to find information about these commands.",
                 zh: "使用並理解 pushd 和 popd；在 bash 的 man page 裡找到它們的說明",
                 book: "cd /bin ; pushd /lib ; pushd /proc ; popd ; popd ; man bash → /pushd",
                 steps: [.cd(.path("/bin")), .pushd("/lib"), .pushd("/proc"), .popd, .popd,
                         .run("MANPAGER=cat MANWIDTH=80 man bash | col -bx | grep -F -- pushd")],
                 note: "目錄堆疊由 app 維護；man 用 MANPAGER=cat 一次輸出全文，再接「搜尋」拼塊（取代 man 裡的 /pushd）") { c in
            let stacks = c.results.compactMap(\.stack)
            let want = [["/lib", "/bin"], ["/proc", "/lib", "/bin"], ["/lib", "/bin"], ["/bin"]]
            return expect(stacks == want, "堆疊應該依序是 \(want)，實際：\(stacks)")
                + expect(c.session.cwd == "/bin", "最後應該回到 /bin，實際：\(c.session.cwd)")
                + expect(c.output.contains("pushd [-n] [dir]"), "man bash 應該找到 pushd 的語法 pushd [-n] [dir]")
        },
    ]
)
