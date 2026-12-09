【實機回饋】分頁、檔案拼塊的畫面都正常，實際操作時發現一個顯示問題，請修正。**只修改 `OutputLogView.swift`**，其他檔案不要動。

## 問題
輸出紀錄裡，**多行**的指令（用「輸入文字」輸入多行、存到檔案時產生的 here document）提示字元位置不對。執行
```
cat <<'EOF' > count.txt
One
Two
Three
Four
Five
EOF
```
之後，輸出紀錄顯示成：
```
  $ cat <<'EOF' > count.txt
  One
  Two
~ Three
  Four
  Five
  EOF
```
目前位置 `~` 跑到中間那一行的左邊。應該是：
```
~ $ cat <<'EOF' > count.txt
One
…
```
也就是 `~` 和第一行的 `$` 在同一行。單行的指令（例如 `~ $ ls -l`）顯示正確。

## 已知事實
- 提示字元那一列是 `HStack`，裡面是目前位置的 `Text` 和 `"$ " + entry.command` 的 `Text`；`entry.command` 可能含有換行。

## 第一次修正的結果（不對）
上一次的修改只把指令那一格改成 `Text("~ $ " + entry.command)`：
- 畫面變成第一行 `~ $ cat …`，但中間那一行左邊**仍然有原本的 `~`**（出現兩個 `~`）。
- 目前位置不一定是 `~`：在 `/etc` 執行時應該顯示 `/etc $ …`，不能寫死。目前位置要用 `entry.directory`（可能是空字串，空的時候不顯示）。

## 要求
- 多行指令時，目前位置要和指令的第一行在同一行；單行指令的顯示不變。
- 其他（不換行、左右捲動、停止按鈕、顏色、字型）都不要改。

請輸出完整的 `OutputLogView.swift`，前一行寫 `// File: OutputLogView.swift`。
