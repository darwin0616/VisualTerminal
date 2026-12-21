# 測試用 SSH 伺服器：帳號 tester / 密碼 tester
# - Debian（和 linuxfun 課本相同的 GNU 工具與 bash），裝好 man pages 給第 7 章與第 8 章第 18 題使用
# - 容器內可執行 docker（透過掛載的 docker.sock 看到 Mac 上的容器）
# - 建好課本練習會用到、但容器裡原本沒有的 /boot、/boot/grub
# - 第 9 章：file、wget、rename（perl 版，和課本 Debian 相同）；容器內 http://localhost:8080/ 提供 wolf.jpg、LinuxFun.pdf 下載
#   （課本網址的 wolf.jpg 已經 404，而且測試不應依賴外部網站；檔案由 make-files.swift 產生）
# - 第 10 章：/etc/services（netbase）、strings（binutils）
# - 第 11 章：/sbin 裡的 ifconfig（net-tools）、fdisk、parted、grub-install（grub2-common）、shutdown（systemd-sysv）
#   執行時另需 --device（block 裝置）與 --security-opt systempaths=unconfined（/proc 不遮蔽），見 README
FROM docker:27-cli AS dockercli

FROM debian:bookworm-slim
# slim 映像預設不安裝 man pages：移除這個排除設定
RUN rm -f /etc/dpkg/dpkg.cfg.d/docker \
 && apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      openssh-server bash coreutils grep sed gawk procps man-db manpages bsdextrautils less \
      file wget rename binutils netbase busybox \
      net-tools fdisk parted grub2-common systemd-sysv \
 && apt-get install -y --reinstall --no-install-recommends bash coreutils grep sed findutils util-linux \
 && rm -rf /var/lib/apt/lists/* \
 && mandb -q \
 && mkdir -p /run/sshd /boot/grub/fonts /boot/grub/i386-pc \
 && printf 'set default=0\nset timeout=5\n' > /boot/grub/grub.cfg \
 && head -c 2400000 /dev/zero > /boot/vmlinuz-6.1.0-test-amd64 \
 && head -c 31000000 /dev/zero > /boot/initrd.img-6.1.0-test-amd64 \
 && head -c 83000 /dev/zero > /boot/config-6.1.0-test-amd64 \
 && head -c 2200 /dev/zero > /boot/grub/fonts/unicode.pf2 \
 && useradd -m -s /bin/bash tester && echo "tester:tester" | chpasswd \
 && groupadd -f -g 0 root && usermod -aG root tester \
 && sed -i 's/^#\?PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config
COPY --from=dockercli /usr/local/bin/docker /usr/local/bin/docker
COPY files/wolf.jpg /srv/www/files/studentfiles/wolf.jpg
COPY files/LinuxFun.pdf /srv/www/files/books/LinuxFun.pdf
# 第 20 章：bzip2、cal（ncal）、locate（plocate）。放在獨立的一層，前面的層（包含 SSH 主機金鑰）可以沿用快取
# updatedb 預設略過 overlay 檔案系統，容器的根目錄就是 overlay，所以要拿掉；先建立一次系統索引
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends bzip2 ncal plocate \
 && rm -rf /var/lib/apt/lists/* \
 && sed -i 's/ overlay\(fs\)\{0,1\}\b//g' /etc/updatedb.conf \
 && updatedb
# 第 23 章：Korn shell（#!/bin/ksh）。同樣放在獨立的一層
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends ksh \
 && rm -rf /var/lib/apt/lists/*
EXPOSE 22
# 下載用的網站只聽 127.0.0.1（容器內），sshd 在前景
# 第 11 章：對應進來的 block 裝置只給 root 讀（tester 只需要用 ls -l 看到它是 b）；
# 建立登入紀錄 /run/utmp（一般系統開機時建立，容器不會開機），who am i 才查得到有終端機的登入
CMD ["/bin/sh", "-c", "chmod 600 /dev/sda 2>/dev/null; install -m 664 -g utmp /dev/null /run/utmp; busybox httpd -p 127.0.0.1:8080 -h /srv/www && exec /usr/sbin/sshd -D -e"]
