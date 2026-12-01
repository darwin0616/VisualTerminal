# 測試用 SSH 伺服器：帳號 tester / 密碼 tester
# - Debian（和 linuxfun 課本相同的 GNU 工具與 bash），裝好 man pages 給第 7 章與第 8 章第 18 題使用
# - 容器內可執行 docker（透過掛載的 docker.sock 看到 Mac 上的容器）
# - 建好課本練習會用到、但容器裡原本沒有的 /boot、/boot/grub
FROM docker:27-cli AS dockercli

FROM debian:bookworm-slim
# slim 映像預設不安裝 man pages：移除這個排除設定
RUN rm -f /etc/dpkg/dpkg.cfg.d/docker \
 && apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      openssh-server bash coreutils grep sed gawk procps man-db manpages bsdextrautils less \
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
EXPOSE 22
CMD ["/usr/sbin/sshd", "-D", "-e"]
