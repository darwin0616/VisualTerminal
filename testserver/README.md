# 測試用 SSH 伺服器

只供開發測試，只綁定在本機 127.0.0.1:2222。

    docker build -t vt-sshd testserver
    docker run -d --name vt-sshd --restart unless-stopped -p 127.0.0.1:2222:22 -v /var/run/docker.sock:/var/run/docker.sock --device /dev/vda:/dev/sda:r --security-opt systempaths=unconfined vt-sshd

帳號 `tester`、密碼 `tester`。容器內的 `docker` 指令會看到 Mac 上的容器。

第 11 章需要的兩個執行參數：
- `--device /dev/vda:/dev/sda:r`：把 Docker 虛擬機的磁碟以唯讀對應成 `/dev/sda`，讓 `ls -l /dev/sd*` 看得到 block 裝置（容器啟動時改成只有 root 能讀）。
- `--security-opt systempaths=unconfined`：Docker 預設把 `/proc/interrupts` 等檔案遮蔽成 `/dev/null`，課本第 9 題要看它的內容。
