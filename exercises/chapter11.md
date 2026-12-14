# 第 11 章 the Linux file tree（練習 11.10，14 題）

- 來源：*Linux Fundamentals*（Paul Cobbaut，linuxfun.pdf）第 11 章，解答見 11.11。
- 執行方式：`.build/debug/vt-exercises 11 --trust`（測試伺服器 127.0.0.1:2222）
- 第 3 題起在 `~/test` 執行，結束後刪除 `~/test`。
- 測試伺服器新增：net-tools、fdisk、parted、grub2-common、systemd-sysv（第 11 題）；執行時加 `--device /dev/vda:/dev/sda:r`（第 5 題）、`--security-opt systempaths=unconfined`（第 9 題），啟動時建立 `/run/utmp`（第 13 題），見 [`testserver/README.md`](../testserver/README.md)。

## 目前狀態：核心 14/14、拼塊 14/14（`vt-device-blocks`，見 [`evaluation/06-device-blocks.md`](../evaluation/06-device-blocks.md)）

「實際執行的操作」就是之後拼塊必須產生的指令。

| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |
|---|---|---|---|---|
| 1 | /bin/cat、/bin/dd、/bin/echo 存在嗎？它們是什麼類型的檔案？<br><sub>三個檔案一起列出、一起判斷類型（「列出目錄」與「檔案類型」都可以填多個路徑）</sub> | `ls /bin/cat ; file /bin/cat（dd、echo 各一次）` | `ls /bin/cat /bin/dd /bin/echo`<br>`file /bin/cat /bin/dd /bin/echo` | ✅ |
| 2 | /boot 裡的 Linux 核心檔（vmlinu*）有多大？<br><sub>測試伺服器是容器，沒有真正的核心；/boot/vmlinuz-6.1.0-test-amd64 是 2.3M 的替代檔</sub> | `ls -lh /boot/vm*` | `ls -lh /boot/vm*` | ✅ |
| 3 | 建立 ~/test，進去後用 dd 從 /dev/zero 複製 100 bytes 到 zeroes.txt，再用 od 顯示。/dev/zero 是什麼？<br><sub>新拼塊「複製位元組（dd）」：來源、目的地、區塊大小、次數；「位元組內容（od）」。dd 的統計（1+0 records in…）印在 stderr</sub> | `mkdir ~/test ; cd ~/test ; dd if=/dev/zero of=zeroes.txt count=1 bs=100 ; od zeroes.txt` | `mkdir ~/test`<br>`cd ~/test`<br>`dd if=/dev/zero of=zeroes.txt count=1 bs=100`<br>`od zeroes.txt` | ✅ |
| 4 | 用 dd 從 /dev/random 複製 100 bytes 到 random.txt，再用 od 顯示。/dev/random 是什麼？ | `dd if=/dev/random of=random.txt count=1 bs=100 ; od random.txt` | `dd if=/dev/random of=random.txt count=1 bs=100`<br>`od random.txt` | ✅ |
| 5 | 執行這兩個 ls，看每行的第一個字元：第一個是 block（b）裝置，第二個是 character（c）裝置。兩者有什麼不同？<br><sub>現在的系統已經沒有 /dev/hd*（IDE 硬碟），容器裡也沒有滑鼠，所以兩個 ls 都會對不存在的部分顯示錯誤、結束碼 2，但存在的裝置照常列出。測試伺服器把 Docker 虛擬機的磁碟對應成 /dev/sda</sub> | `ls -l /dev/sd* /dev/hd* ; ls -l /dev/tty* /dev/input/mou*` | `ls -l /dev/sd* /dev/hd*`<br>`ls -l /dev/tty* /dev/input/mou*` | ✅ |
| 6 | 用 cat 顯示 /etc/hosts 和 /etc/resolv.conf。這兩個檔案的用途是什麼？ | `cat /etc/hosts /etc/resolv.conf` | `cat /etc/hosts /etc/resolv.conf` | ✅ |
| 7 | /etc/skel/ 裡有檔案嗎？也看看隱藏檔。 | `ls -al /etc/skel/` | `ls -al /etc/skel/` | ✅ |
| 8 | 顯示 /proc/cpuinfo。這台 Linux 是什麼架構？<br><sub>課本說會看到 Intel；測試伺服器在 Apple 晶片上，ARM 的 cpuinfo 沒有型號名稱，只有 CPU implementer 等欄位（uname -m 是 aarch64）</sub> | `cat /proc/cpuinfo` | `cat /proc/cpuinfo` | ✅ |
| 9 | 顯示 /proc/interrupts。這個檔案多大？存在哪裡？<br><sub>大小是 0，但內容不是空的：/proc 是虛擬檔案系統，內容由核心即時產生。Docker 預設會把它遮蔽成空檔，測試伺服器已取消遮蔽</sub> | `cat /proc/interrupts（大小用 ls -l）` | `cat /proc/interrupts`<br>`ls -l /proc/interrupts` | ✅ |
| 10 | 能進入 /root 嗎？裡面有（隱藏）檔案嗎？<br><sub>兩個操作都會失敗（Permission denied），這就是答案；cd 失敗時目前位置不變</sub> | `cd /root（一般使用者不能進入）` | `cd /root`<br>`ls -a /root` | ✅ |
| 11 | ifconfig、fdisk、parted、shutdown、grub-install 在 /sbin 裡嗎？為什麼放 /sbin 不放 /bin？<br><sub>Debian 12 的 /sbin 是 /usr/sbin 的捷徑；shutdown 是 systemctl 的捷徑。測試伺服器已安裝 net-tools、fdisk、parted、grub2-common、systemd-sysv</sub> | `（只有說明：這些是給系統管理員用的）` | `ls -l /sbin/ifconfig /sbin/fdisk /sbin/parted /sbin/shutdown /sbin/grub-install` | ✅ |
| 12 | /var/log 是檔案還是目錄？/var/spool 呢？<br><sub>用「檔案類型」判斷</sub> | `（只有答案：都是目錄）` | `file /var/log /var/spool` | ✅ |
| 13 | 開兩個終端機，都執行 who am i，再從一個終端機 echo 一個字到另一個。<br><sub>新拼塊「終端機裝置」：在分頁 2 用終端機裝置（pty）執行 tty、who am i 並保持開啟；分頁 1 用「輸入文字＋存到檔案」把 Hello 寫到分頁 2 顯示的裝置（/dev/pts/N）。一般拼塊沒有終端機裝置，所以分頁 1 的 who am i 沒有輸出</sub> | `echo Hello > /dev/pts/1` | `［第二個終端機］tty; who am i; sleep infinity`<br>`echo Hello > /dev/pts/N`<br>`［第二個終端機］Ctrl-C` | ✅ |
| 14 | 讀 random 的說明文件，解釋 /dev/random 和 /dev/urandom 的差別。<br><sub>和第 8 章相同：MANPAGER=cat 一次輸出全文、col -bx 去掉粗體的控制字元（「說明文件」拼塊的固定寫法）</sub> | `man 4 random` | `MANPAGER=cat MANWIDTH=80 man 4 random \| col -bx` | ✅ |

## 這一章新增的核心功能

1. **終端機裝置（pty）**：`CommandRunner.runInTerminal`。SSH 先送 pty 請求（xterm、80×24）再執行指令，不送 EOF（保持開啟，按停止才結束），並把終端機輸出的 `\r\n` 換回 `\n`（`TerminalNewlines`，處理被切在兩段資料之間的情況）。這台 Mac 先照一般方式執行。
2. **`ShellQuote.operand`**：`dd` 的 `if=`、`of=`。`=` 後面的 `~` 只有 bash 會展開，zsh、sh 不會，所以 `~` 一律寫成 `"$HOME"`（單元測試實際在 zsh 與 sh 展開確認）。
3. **練習框架**：`.mayFail`（預期失敗的操作，例如 `cd /root`）、`.startTerminal`（第二個終端機用 pty）、`.runWithSecondTTY`（指令裡的 `{tty}` 換成第二個終端機顯示的裝置）。

## 測試伺服器的問題（已處理）

| 題 | 問題 | 處理 |
|---|---|---|
| 5 | 容器裡沒有任何 block 裝置 | 把 Docker 虛擬機的磁碟唯讀對應成 `/dev/sda`，啟動時改成只有 root 能讀（`ls -l` 仍看得到 `b`） |
| 9 | Docker 把 `/proc/interrupts` 遮蔽成 `/dev/null`，內容是空的 | `--security-opt systempaths=unconfined` |
| 11 | 五個管理工具都沒裝 | 安裝 net-tools、fdisk、parted、grub2-common、systemd-sysv |
| 13 | `who am i` 沒有輸出 | 容器不會開機，沒有登入紀錄 `/run/utmp`；啟動時建立 |

## 和課本不同的地方

| 題 | 課本 | 這裡 | 原因 |
|---|---|---|---|
| 1 | 三個檔案各做一次 `ls`、`file` | 一次列出三個 | 拼塊可以填多個路徑 |
| 2 | 真正的核心檔 | 2.3M 的替代檔 | 容器沒有自己的核心 |
| 5 | 有 `/dev/hd*`、滑鼠 | 兩個 ls 都會對不存在的部分報錯（結束碼 2） | 現在的系統沒有 IDE 硬碟；容器沒有滑鼠。存在的裝置照常列出 |
| 8 | Intel | ARM（aarch64），沒有型號名稱 | 測試伺服器在 Apple 晶片上 |
| 12 | 只有答案 | `file /var/log /var/spool` | 用「檔案類型」判斷 |
| 13 | 兩個終端機視窗都打 `who am i` | 分頁 2 用終端機裝置執行 `tty; who am i; sleep infinity`，分頁 1 把 Hello 寫到它顯示的 `/dev/pts/N` | 一般拼塊沒有終端機裝置，分頁 1 的 `who am i` 沒有輸出；`sleep infinity` 讓分頁 2 保持開啟、接收文字 |

## 拼塊需求

| 拼塊 | 指令 | 題 | 備註 |
|---|---|---|---|
| 複製位元組（新，寫入） | `dd if=來源 of=目的地 count=N bs=M` | 3、4 | `if=`／`of=` 用 `ShellQuote.operand`；目的地是 `/dev/` 開頭時不組指令（新手工具不寫入裝置） |
| 位元組內容（新） | `od [-c \| -t x1] 檔案…` | 3、4 | 八進位（預設）、字元、十六進位 |
| 終端機裝置（新） | `tty; who am i`（＋`; sleep infinity` 保持開啟） | 13 | 用 pty 執行；只能單獨使用 |
| 列出目錄、檔案類型、讀取檔案、切換目錄、說明文件、建立目錄 | 現有 | 1、2、5～12、14 | `cd /root` 失敗時位置不變（第 8 章已有） |
| 輸入文字＋存到檔案 | `echo Hello > /dev/pts/N` | 13 | 現有 |
