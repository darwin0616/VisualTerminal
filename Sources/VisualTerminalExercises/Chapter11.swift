import Foundation
import VisualTerminalCore

/// linuxfun 第 11 章 the Linux file tree：11.10 practice 的 14 題（解答見 11.11）
/// 測試伺服器需要：--device（block 裝置 /dev/sda）、systempaths=unconfined（/proc 不遮蔽）、/run/utmp（who am i），見 testserver/README.md
public let chapter11 = Chapter(
    number: 11,
    title: "the Linux file tree",
    setup: "if [ -e test ]; then echo \"家目錄已經有 test，為了避免覆蓋，請先移走再執行練習\" >&2; exit 1; fi",
    teardown: "rm -rf test",
    exercises: [
        Exercise(1, "Does the file /bin/cat exist ? What about /bin/dd and /bin/echo. What is the type of these files ?",
                 zh: "/bin/cat、/bin/dd、/bin/echo 存在嗎？它們是什麼類型的檔案？",
                 book: "ls /bin/cat ; file /bin/cat（dd、echo 各一次）",
                 steps: [.run("ls /bin/cat /bin/dd /bin/echo"), .run("file /bin/cat /bin/dd /bin/echo")],
                 note: "三個檔案一起列出、一起判斷類型（「列出目錄」與「檔案類型」都可以填多個路徑）") { c in
            let ls = c.results[0].output, file = c.output
            return expect(ls == "/bin/cat\n/bin/dd\n/bin/echo\n", "三個檔案都應該存在：\(ls.debugDescription)")
                + expect(["cat", "dd", "echo"].allSatisfy { c.has("/bin/\($0)", "ELF") }, "三個都應該是 ELF 執行檔：\(file)")
        },
        Exercise(2, "What is the size of the Linux kernel file(s) (vmlinu*) in /boot ?", zh: "/boot 裡的 Linux 核心檔（vmlinu*）有多大？",
                 book: "ls -lh /boot/vm*", steps: [.run("ls -lh /boot/vm*")],
                 note: "測試伺服器是容器，沒有真正的核心；/boot/vmlinuz-6.1.0-test-amd64 是 2.3M 的替代檔") { c in
            expect(c.lines.count == 1 && c.output.contains("2.3M") && c.output.contains("/boot/vmlinuz-"), "應該列出 2.3M 的 vmlinuz：\(c.output)")
        },
        Exercise(3, "Create a directory ~/test. Then issue the following commands: cd ~/test ; dd if=/dev/zero of=zeroes.txt count=1 bs=100 ; od zeroes.txt",
                 zh: "建立 ~/test，進去後用 dd 從 /dev/zero 複製 100 bytes 到 zeroes.txt，再用 od 顯示。/dev/zero 是什麼？",
                 book: "mkdir ~/test ; cd ~/test ; dd if=/dev/zero of=zeroes.txt count=1 bs=100 ; od zeroes.txt",
                 steps: [.run("mkdir ~/test"), .cd(.path("~/test")), .run("dd if=/dev/zero of=zeroes.txt count=1 bs=100"), .run("od zeroes.txt")],
                 note: "新拼塊「複製位元組（dd）」：來源、目的地、區塊大小、次數；「位元組內容（od）」。dd 的統計（1+0 records in…）印在 stderr") { c in
            let dd = c.results[2].output
            return expect(c.session.cwd == c.home + "/test", "目前位置應該是 ~/test")
                + expect(dd.contains("1+0 records in") && dd.contains("100 bytes"), "dd 應該複製 1 個 100 bytes 的區塊：\(dd)")
                + expect(c.output == "0000000 000000 000000 000000 000000 000000 000000 000000 000000\n*\n0000140 000000 000000\n0000144\n",
                         "od 應該顯示全部是 0（* 表示和上一行相同、省略），最後 4 bytes 一行，共 0144（八進位）＝100 bytes：\(c.output.debugDescription)")
        },
        Exercise(4, "Now issue the following command: dd if=/dev/random of=random.txt count=1 bs=100 ; od random.txt",
                 zh: "用 dd 從 /dev/random 複製 100 bytes 到 random.txt，再用 od 顯示。/dev/random 是什麼？",
                 book: "dd if=/dev/random of=random.txt count=1 bs=100 ; od random.txt",
                 steps: [.run("dd if=/dev/random of=random.txt count=1 bs=100"), .run("od random.txt")]) { c in
            let size = try await c.verify("stat -c %s ~/test/random.txt").stdout
            return expect(size == "100\n", "random.txt 應該是 100 bytes：\(size)")
                + expect(c.lines.count == 8 && c.lines.last == "0000144" && !c.output.contains("*"),
                         "od 應該是 7 行亂數＋結尾 0000144，不會有重複（*）：\(c.output)")
        },
        Exercise(5, "Issue the following two commands, and look at the first character of each output line. ls -l /dev/sd* /dev/hd* ; ls -l /dev/tty* /dev/input/mou*",
                 zh: "執行這兩個 ls，看每行的第一個字元：第一個是 block（b）裝置，第二個是 character（c）裝置。兩者有什麼不同？",
                 book: "ls -l /dev/sd* /dev/hd* ; ls -l /dev/tty* /dev/input/mou*",
                 steps: [.mayFail(.run("ls -l /dev/sd* /dev/hd*")), .mayFail(.run("ls -l /dev/tty* /dev/input/mou*"))],
                 note: "現在的系統已經沒有 /dev/hd*（IDE 硬碟），容器裡也沒有滑鼠，所以兩個 ls 都會對不存在的部分顯示錯誤、結束碼 2，但存在的裝置照常列出。測試伺服器把 Docker 虛擬機的磁碟對應成 /dev/sda") { c in
            let block = c.results[0].output, char = c.results[1].output
            return expect(block.split(separator: "\n").contains { $0.hasPrefix("b") && $0.hasSuffix("/dev/sda") }, "第一個 ls 應該有 b 開頭的 /dev/sda：\(block)")
                + expect(char.split(separator: "\n").contains { $0.hasPrefix("c") && $0.hasSuffix("/dev/tty") }, "第二個 ls 應該有 c 開頭的 /dev/tty：\(char)")
        },
        Exercise(6, "Use cat to display /etc/hosts and /etc/resolv.conf. What is your idea about the purpose of these files ?",
                 zh: "用 cat 顯示 /etc/hosts 和 /etc/resolv.conf。這兩個檔案的用途是什麼？",
                 book: "cat /etc/hosts /etc/resolv.conf", steps: [.run("cat /etc/hosts /etc/resolv.conf")]) { c in
            expect(c.output.contains("127.0.0.1\tlocalhost") && c.output.contains("nameserver "), "應該看到 localhost 的 IP 與 nameserver：\(c.output)")
        },
        Exercise(7, "Are there any files in /etc/skel/ ? Check also for hidden files.", zh: "/etc/skel/ 裡有檔案嗎？也看看隱藏檔。",
                 book: "ls -al /etc/skel/", steps: [.run("ls -al /etc/skel/")]) { c in
            expect([".bashrc", ".profile", ".bash_logout"].allSatisfy { f in c.lines.contains { $0.hasSuffix(" " + f) } }, "應該有 .bashrc、.profile、.bash_logout：\(c.output)")
        },
        Exercise(8, "Display /proc/cpuinfo. On what architecture is your Linux running ?", zh: "顯示 /proc/cpuinfo。這台 Linux 是什麼架構？",
                 book: "cat /proc/cpuinfo", steps: [.run("cat /proc/cpuinfo")],
                 note: "課本說會看到 Intel；測試伺服器在 Apple 晶片上，ARM 的 cpuinfo 沒有型號名稱，只有 CPU implementer 等欄位（uname -m 是 aarch64）") { c in
            expect(c.output.hasPrefix("processor") && c.output.contains("CPU implementer"), "應該是 ARM 的 cpuinfo：\(c.output.prefix(200))")
        },
        Exercise(9, "Display /proc/interrupts. What is the size of this file ? Where is this file stored ?", zh: "顯示 /proc/interrupts。這個檔案多大？存在哪裡？",
                 book: "cat /proc/interrupts（大小用 ls -l）", steps: [.run("cat /proc/interrupts"), .run("ls -l /proc/interrupts")],
                 note: "大小是 0，但內容不是空的：/proc 是虛擬檔案系統，內容由核心即時產生。Docker 預設會把它遮蔽成空檔，測試伺服器已取消遮蔽") { c in
            let content = c.results[0].output
            return expect(content.contains("CPU0") && content.split(separator: "\n").count > 3, "內容應該有 CPU0 與多行中斷：\(content.prefix(200))")
                + expect(c.lines.count == 1 && c.output.split(separator: " ", omittingEmptySubsequences: true)[safe: 4] == "0", "ls -l 的大小應該是 0：\(c.output)")
        },
        Exercise(10, "Can you enter the /root directory ? Are there (hidden) files ?", zh: "能進入 /root 嗎？裡面有（隱藏）檔案嗎？",
                 book: "cd /root（一般使用者不能進入）", steps: [.mayFail(.cd(.path("/root"))), .mayFail(.run("ls -a /root"))],
                 note: "兩個操作都會失敗（Permission denied），這就是答案；cd 失敗時目前位置不變") { c in
            expect(c.results[0].output.contains("/root") && c.session.cwd == c.home + "/test", "cd /root 應該失敗、位置仍是 ~/test：\(c.results[0].output)")
                + expect(c.output.contains("Permission denied") && c.results[1].exitCode == 2, "ls -a /root 應該 Permission denied：\(c.output)")
        },
        Exercise(11, "Are ifconfig, fdisk, parted, shutdown and grub-install present in /sbin ? Why are these binaries in /sbin and not in /bin ?",
                 zh: "ifconfig、fdisk、parted、shutdown、grub-install 在 /sbin 裡嗎？為什麼放 /sbin 不放 /bin？",
                 book: "（只有說明：這些是給系統管理員用的）",
                 steps: [.run("ls -l /sbin/ifconfig /sbin/fdisk /sbin/parted /sbin/shutdown /sbin/grub-install")],
                 note: "Debian 12 的 /sbin 是 /usr/sbin 的捷徑；shutdown 是 systemctl 的捷徑。測試伺服器已安裝 net-tools、fdisk、parted、grub2-common、systemd-sysv") { c in
            expect(c.lines.count == 5 && ["ifconfig", "fdisk", "parted", "shutdown", "grub-install"].allSatisfy { n in c.lines.contains { $0.contains("/sbin/" + n) } },
                   "五個都應該存在：\(c.output)")
        },
        Exercise(12, "Is /var/log a file or a directory ? What about /var/spool ?", zh: "/var/log 是檔案還是目錄？/var/spool 呢？",
                 book: "（只有答案：都是目錄）", steps: [.run("file /var/log /var/spool")],
                 note: "用「檔案類型」判斷") { c in
            expect(c.has("/var/log", "directory") && c.has("/var/spool", "directory"), "兩個都應該是 directory：\(c.output)")
        },
        Exercise(13, "Open two command prompts and issue the who am i in both. Then try to echo a word from one terminal to the other.",
                 zh: "開兩個終端機，都執行 who am i，再從一個終端機 echo 一個字到另一個。",
                 book: "echo Hello > /dev/pts/1",
                 steps: [.startTerminal("tty; who am i; sleep infinity"), .runWithSecondTTY("echo Hello > {tty}"), .stop],
                 note: "新拼塊「終端機裝置」：在分頁 2 用終端機裝置（pty）執行 tty、who am i 並保持開啟；分頁 1 用「輸入文字＋存到檔案」把 Hello 寫到分頁 2 顯示的裝置（/dev/pts/N）。一般拼塊沒有終端機裝置，所以分頁 1 的 who am i 沒有輸出") { c in
            let second = c.output
            return expect(second.hasPrefix("/dev/pts/"), "分頁 2 應該先顯示 /dev/pts/N：\(second.debugDescription)")
                + expect(second.contains("tester ") && second.contains("pts/"), "who am i 應該顯示 tester 與 pts：\(second.debugDescription)")
                + expect(second.hasSuffix("Hello\n"), "分頁 2 應該收到 Hello：\(second.debugDescription)")
                + expect(try await c.verify("pgrep -u tester -x sleep").exitCode != 0, "停止後伺服器上不應留下 sleep")
        },
        Exercise(14, "Read the man page of random and explain the difference between /dev/random and /dev/urandom.",
                 zh: "讀 random 的說明文件，解釋 /dev/random 和 /dev/urandom 的差別。",
                 book: "man 4 random", steps: [.run("MANPAGER=cat MANWIDTH=80 man 4 random | col -bx")],
                 note: "和第 8 章相同：MANPAGER=cat 一次輸出全文、col -bx 去掉粗體的控制字元（「說明文件」拼塊的固定寫法）") { c in
            expect(c.output.contains("/dev/urandom") && c.output.hasPrefix("random(4)"), "應該是 random(4) 的說明文件：\(c.output.prefix(200))")
        },
    ]
)

private extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
