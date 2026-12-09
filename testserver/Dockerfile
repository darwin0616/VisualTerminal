# 測試用 SSH 伺服器：帳號 tester / 密碼 tester
# - Debian（和 linuxfun 課本相同的 GNU 工具與 bash），裝好 man pages 給第 7 章與第 8 章第 18 題使用
# - 容器內可執行 docker（透過掛載的 docker.sock 看到 Mac 上的容器）
# - 建好課本練習會用到、但容器裡原本沒有的 /boot、/boot/grub
# - 第 9 章：file、wget、rename（perl 版，和課本 Debian 相同）；容器內 http://localhost:8080/ 提供 wolf.jpg、LinuxFun.pdf 下載
#   （課本網址的 wolf.jpg 已經 404，而且測試不應依賴外部網站；檔案由 make-files.swift 產生）
# - 第 10 章：/etc/services（netbase）、strings（binutils）
FROM docker:27-cli AS dockercli

FROM debian:bookworm-slim
# slim 映像預設不安裝 man pages：移除這個排除設定
RUN rm -f /etc/dpkg/dpkg.cfg.d/docker \
 && apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      openssh-server bash coreutils grep sed gawk procps man-db manpages bsdextrautils less \
      file wget rename binutils netbase busybox \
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
EXPOSE 22
# 下載用的網站只聽 127.0.0.1（容器內），sshd 在前景
CMD ["/bin/sh", "-c", "busybox httpd -p 127.0.0.1:8080 -h /srv/www && exec /usr/sbin/sshd -D -e"]
