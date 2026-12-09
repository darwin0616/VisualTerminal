import Foundation
import VisualTerminalCore

/// 測試伺服器（testserver）容器內的下載網站：課本網址的 wolf.jpg 已經 404，而且測試不應依賴外部網站
public let chapter09DownloadBase = "http://localhost:8080/files"

/// 第 6 題「把 yesterday.txt 的時間改成昨天」用的 touch -t 時間（昨天的這個時刻，精確到分）
public let chapter09YesterdayStamp: String = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyyMMddHHmm"
    return f.string(from: Date().addingTimeInterval(-86_400))
}()

extension ExerciseContext {
    /// file 的輸出會用空白對齊檔名：找「檔名:」開頭、含有指定文字的那一行
    func has(_ name: String, _ text: String) -> Bool {
        lines.contains { $0.hasPrefix(name + ":") && $0.contains(text) }
    }
}

/// linuxfun 第 9 章 working with files：9.9 practice 的 15 題（解答見 9.10）
public let chapter09 = Chapter(
    number: 9,
    title: "working with files",
    // 練習會下載檔案、建立目錄；家目錄已有同名的東西就停止，不覆蓋使用者的檔案
    setup: "for f in wolf.jpg wolf.pdf LinuxFun.pdf touched testbackup etcbackup; do if [ -e \"$f\" ]; then echo \"家目錄已經有 $f，為了避免覆蓋，請先移走再執行練習\" >&2; exit 1; fi; done",
    // setup 已確認這些名稱原本不存在，所以都是練習建立的
    teardown: "rm -f wolf.jpg wolf.pdf LinuxFun.pdf; rm -rf touched testbackup etcbackup",
    exercises: [
        Exercise(1, "List the files in the /bin directory", zh: "列出 /bin 裡的檔案",
                 book: "ls /bin", steps: [.run("ls /bin")]) { c in
            expect(c.lines.contains("bash") && c.lines.contains("cat"), "應該看到 bash、cat")
        },
        Exercise(2, "Display the type of file of /bin/cat, /etc/passwd and /usr/bin/passwd.", zh: "顯示 /bin/cat、/etc/passwd、/usr/bin/passwd 的檔案類型",
                 book: "file /bin/cat /etc/passwd /usr/bin/passwd", steps: [.run("file /bin/cat /etc/passwd /usr/bin/passwd")],
                 note: "新拼塊「檔案類型」（file），可放多個路徑") { c in
            let line = { (p: String) in c.lines.first { $0.hasPrefix(p + ":") } ?? "" }
            return expect(line("/bin/cat").contains("ELF"), "/bin/cat 應該是 ELF 執行檔：\(line("/bin/cat"))")
                + expect(line("/etc/passwd").contains("ASCII text"), "/etc/passwd 應該是 ASCII text：\(line("/etc/passwd"))")
                + expect(line("/usr/bin/passwd").contains("setuid"), "/usr/bin/passwd 應該是 setuid 執行檔：\(line("/usr/bin/passwd"))")
        },
        Exercise("3a", "Download wolf.jpg and LinuxFun.pdf from http://linux-training.be", zh: "下載 wolf.jpg 與 LinuxFun.pdf",
                 book: "wget http://linux-training.be/files/studentfiles/wolf.jpg ; wget http://linux-training.be/files/books/LinuxFun.pdf",
                 steps: [.run("wget \(chapter09DownloadBase)/studentfiles/wolf.jpg"), .run("wget \(chapter09DownloadBase)/books/LinuxFun.pdf")],
                 note: "新拼塊「下載」（wget）。課本網址的 wolf.jpg 已經 404，改從測試伺服器內的網站下載（同樣的路徑與檔名）") { c in
            let r = try await c.verify("cd && ls wolf.jpg LinuxFun.pdf")
            return expect(r.exitCode == 0, "家目錄應該有 wolf.jpg 與 LinuxFun.pdf")
                + expect(c.results.allSatisfy { $0.output.contains("saved") }, "wget 應該顯示 saved")
        },
        Exercise("3b", "Display the type of file of wolf.jpg and LinuxFun.pdf", zh: "顯示 wolf.jpg 與 LinuxFun.pdf 的檔案類型",
                 book: "file wolf.jpg LinuxFun.pdf", steps: [.run("file wolf.jpg LinuxFun.pdf")]) { c in
            expect(c.has("wolf.jpg", "JPEG image data"), "wolf.jpg 應該是 JPEG：\(c.output)")
                + expect(c.has("LinuxFun.pdf", "PDF document"), "LinuxFun.pdf 應該是 PDF：\(c.output)")
        },
        Exercise("3c", "Rename wolf.jpg to wolf.pdf (use mv).", zh: "用 mv 把 wolf.jpg 改名成 wolf.pdf",
                 book: "mv wolf.jpg wolf.pdf", steps: [.run("mv wolf.jpg wolf.pdf")],
                 note: "新拼塊「搬移／改名」（mv）") { c in
            let r = try await c.verify("cd && test ! -e wolf.jpg && test -f wolf.pdf")
            return expect(r.exitCode == 0, "wolf.jpg 應該不見了、wolf.pdf 存在")
        },
        Exercise("3d", "Display the type of file of wolf.pdf and LinuxFun.pdf.", zh: "顯示 wolf.pdf 與 LinuxFun.pdf 的檔案類型",
                 book: "file wolf.pdf LinuxFun.pdf", steps: [.run("file wolf.pdf LinuxFun.pdf")],
                 note: "重點：副檔名改了，file 仍判斷出 JPEG") { c in
            expect(c.has("wolf.pdf", "JPEG image data"), "wolf.pdf 仍應該是 JPEG：\(c.output)")
                + expect(c.has("LinuxFun.pdf", "PDF document"), "LinuxFun.pdf 應該是 PDF")
        },
        Exercise(4, "Create a directory ~/touched and enter it.", zh: "建立 ~/touched 並進入",
                 book: "mkdir ~/touched ; cd ~/touched",
                 steps: [.run("mkdir " + ShellQuote.path("~/touched")), .cd(.path("~/touched"))]) { c in
            expect(c.session.cwd == c.home + "/touched", "目前位置應該是 ~/touched，實際：\(c.session.cwd)")
        },
        Exercise(5, "Create the files today.txt and yesterday.txt in touched.", zh: "在 touched 裡建立 today.txt 與 yesterday.txt",
                 book: "touch today.txt yesterday.txt", steps: [.run("touch today.txt yesterday.txt")],
                 note: "新拼塊「建立空檔／更新時間」（touch），可放多個檔名") { c in
            let r = try await c.verify("cd ~/touched && stat -c '%n %s' today.txt yesterday.txt")
            return expect(r.stdout == "today.txt 0\nyesterday.txt 0\n", "應該有兩個空檔案：\(r.stdout)")
        },
        Exercise(6, "Change the date on yesterday.txt to match yesterday's date.", zh: "把 yesterday.txt 的日期改成昨天",
                 book: "touch -t 200810251405 yesterday.txt (substitute 20081025 with yesterday)",
                 steps: [.run("touch -t \(chapter09YesterdayStamp) yesterday.txt")],
                 note: "拼塊用日期選擇器（預設昨天），App 算出 -t 的值；時間是伺服器的當地時間") { c in
            let r = try await c.verify("cd ~/touched && date -r yesterday.txt +%Y%m%d%H%M")
            return expect(r.stdout == chapter09YesterdayStamp + "\n", "修改時間應該是 \(chapter09YesterdayStamp)，實際：\(r.stdout)")
        },
        Exercise(7, "Copy yesterday.txt to copy.yesterday.txt", zh: "把 yesterday.txt 複製成 copy.yesterday.txt",
                 book: "cp yesterday.txt copy.yesterday.txt", steps: [.run("cp yesterday.txt copy.yesterday.txt")],
                 note: "新拼塊「複製」（cp）") { c in
            let r = try await c.verify("cd ~/touched && test -f copy.yesterday.txt && test -f yesterday.txt")
            return expect(r.exitCode == 0, "copy.yesterday.txt 與 yesterday.txt 都應該存在")
        },
        Exercise(8, "Rename copy.yesterday.txt to kim", zh: "把 copy.yesterday.txt 改名成 kim",
                 book: "mv copy.yesterday.txt kim", steps: [.run("mv copy.yesterday.txt kim")]) { c in
            let r = try await c.verify("cd ~/touched && ls")
            return expect(r.stdout == "kim\ntoday.txt\nyesterday.txt\n", "touched 裡應該是 kim、today.txt、yesterday.txt：\(r.stdout)")
        },
        Exercise(9, "Create a directory called ~/testbackup and copy all files from ~/touched into it.", zh: "建立 ~/testbackup，把 ~/touched 的所有檔案複製進去",
                 book: "mkdir ~/testbackup ; cp -r ~/touched ~/testbackup/",
                 steps: [.run("mkdir " + ShellQuote.path("~/testbackup")), .run("cp -r " + ShellQuote.glob("~/touched/*") + " " + ShellQuote.path("~/testbackup"))],
                 note: "課本的 cp -r ~/touched ~/testbackup/ 會變成 ~/testbackup/touched/…；題目要的是檔案直接放進去，所以用 ~/touched/*（萬用字元）") { c in
            let r = try await c.verify("cd ~/testbackup && ls")
            return expect(r.stdout == "kim\ntoday.txt\nyesterday.txt\n", "testbackup 裡應該直接是 3 個檔案：\(r.stdout)")
        },
        Exercise(10, "Use one command to remove the directory ~/testbackup and all files into it.", zh: "用一個指令刪除 ~/testbackup 和裡面所有檔案",
                 book: "rm -rf ~/testbackup", steps: [.run("rm -rf " + ShellQuote.path("~/testbackup"))],
                 note: "新拼塊「刪除」（rm，-r 連同目錄內容、-f 不詢問）：寫入拼塊，執行前確認") { c in
            let r = try await c.verify("cd && test ! -e testbackup")
            return expect(r.exitCode == 0, "~/testbackup 應該不存在了")
        },
        Exercise(11, "Create a directory ~/etcbackup and copy all *.conf files from /etc into it. Did you include all subdirectories of /etc ?",
                 zh: "建立 ~/etcbackup，把 /etc 的所有 *.conf 複製進去。有包含 /etc 的子目錄嗎？",
                 book: "cp -r /etc/*.conf ~/etcbackup",
                 steps: [.run("mkdir " + ShellQuote.path("~/etcbackup")), .run("cp " + ShellQuote.glob("/etc/*.conf") + " " + ShellQuote.path("~/etcbackup"))],
                 note: "答案：只複製 /etc 底下第一層的 *.conf，子目錄裡的不會。課本的 -r 在這裡沒有作用，所以省略") { c in
            let copied = try await c.verify("cd ~/etcbackup && ls").stdout
            let top = try await c.verify("cd /etc && ls -d *.conf").stdout
            let deeper = try await c.verify("find /etc -mindepth 2 -name '*.conf' | head -1").stdout
            return expect(copied == top && !copied.isEmpty, "應該和 /etc 第一層的 *.conf 相同")
                + expect(!deeper.isEmpty, "測試伺服器的 /etc 子目錄裡應該也有 *.conf，才看得出差別")
        },
        Exercise(12, "Use rename to rename all *.conf files to *.backup .", zh: "用 rename 把所有 *.conf 改名成 *.backup",
                 book: "rename 's/conf/backup/' *.conf",
                 steps: [.cd(.path("~/etcbackup")), .run("rename " + ShellQuote.quote("s/\\.conf$/.backup/") + " " + ShellQuote.glob("*.conf"))],
                 note: "課本的 's/conf/backup/' 只換第一個 conf：debconf.conf 會變成 debbackup.conf。改成只換結尾的 .conf。新拼塊「批次改名」（Debian 的 perl rename；macOS 沒有）") { c in
            let left = try await c.verify("cd ~/etcbackup && ls | grep -c '\\.conf$'").stdout
            let renamed = try await c.verify("cd ~/etcbackup && ls | grep -c '\\.backup$'").stdout
            let top = try await c.verify("cd /etc && ls -d *.conf | wc -l").stdout
            let debconf = try await c.verify("cd ~/etcbackup && ls debconf.backup").exitCode
            return expect(left == "0\n", "不應該再有 .conf")
                + expect(renamed == top, "改名成 .backup 的數量應該等於 /etc 的 *.conf 數量（\(renamed.trimmingCharacters(in: .whitespacesAndNewlines)) vs \(top.trimmingCharacters(in: .whitespacesAndNewlines))）")
                + expect(debconf == 0, "debconf.conf 應該變成 debconf.backup")
        },
    ]
)
