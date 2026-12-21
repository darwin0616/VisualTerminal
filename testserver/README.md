# 測試用 SSH 伺服器

只供開發測試，只綁定在本機 127.0.0.1:2222。

    docker build -t vt-sshd testserver
    docker run -d --name vt-sshd --restart unless-stopped -p 127.0.0.1:2222:22 -v /var/run/docker.sock:/var/run/docker.sock --device /dev/vda:/dev/sda:r --security-opt systempaths=unconfined vt-sshd

帳號 `tester`、密碼 `tester`。容器內的 `docker` 指令會看到 Mac 上的容器。

第 11 章需要的兩個執行參數：
- `--device /dev/vda:/dev/sda:r`：把 Docker 虛擬機的磁碟以唯讀對應成 `/dev/sda`，讓 `ls -l /dev/sd*` 看得到 block 裝置（容器啟動時改成只有 root 能讀）。
- `--security-opt systempaths=unconfined`：Docker 預設把 `/proc/interrupts` 等檔案遮蔽成 `/dev/null`，課本第 9 題要看它的內容。

## 重建映像時保留主機金鑰

SSH 主機金鑰是建立映像時產生的。快取沒有用上時（例如第 23 章加 ksh 那次），重建後金鑰會改變，App 與驗收工具會發現伺服器指紋不同。重建時先把舊容器改名，換上新容器後把舊的金鑰複製過去，再刪除舊容器：

    docker stop vt-sshd && docker rename vt-sshd vt-sshd-old
    docker run -d --name vt-sshd …（同上）
    for f in ecdsa ed25519 rsa; do for x in "" .pub; do
      docker cp vt-sshd-old:/etc/ssh/ssh_host_${f}_key$x /tmp/ && docker cp /tmp/ssh_host_${f}_key$x vt-sshd:/etc/ssh/ && rm /tmp/ssh_host_${f}_key$x
    done; done
    docker exec vt-sshd sh -c 'chown root:root /etc/ssh/ssh_host_*; chmod 600 /etc/ssh/ssh_host_*_key; chmod 644 /etc/ssh/ssh_host_*.pub'
    docker restart vt-sshd && docker rm vt-sshd-old
