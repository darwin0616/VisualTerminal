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

【目前專案的檔案】
```swift
// File: OutputLogView.swift
// File: OutputLogView.swift
import SwiftUI

struct OutputLogView: View {
    let model: WorkspaceModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("輸出紀錄")
                    .font(.headline)
                Spacer()
                Button("清除紀錄") { model.clearLog() }
                    .disabled(model.log.isEmpty)
            }

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if model.log.isEmpty {
                            Text("尚無輸出紀錄")
                                .foregroundStyle(.secondary)
                                .padding(.top, 20)
                        }
                        ForEach(model.log) { entry in
                            LogEntryView(entry: entry, model: model)
                                .id(entry.id)
                        }
                    }
                    .padding()
                }
                .onChange(of: model.log.last?.output) { _, _ in
                    if let last = model.log.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
        }
        .padding()
        .background(Color(red: 0.13, green: 0.13, blue: 0.15))
        .foregroundStyle(.white)
    }
}

private struct LogEntryView: View {
    let entry: LogEntry
    let model: WorkspaceModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    if !entry.directory.isEmpty {
                        Text(entry.directory + " ")
                            .foregroundStyle(.secondary)
                    }
                    Text("$ " + entry.command)
                        .foregroundStyle(.green)
                }
                .font(.system(.callout, design: .monospaced))
                .fixedSize(horizontal: true, vertical: false)
            }
            if !entry.output.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    Text(entry.output)
                        .font(.system(.callout, design: .monospaced))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
            HStack(spacing: 6) {
                if entry.running {
                    ProgressView()
                        .controlSize(.small)
                    Text("執行中…")
                    Button("停止") { model.stop() }
                        .controlSize(.small)
                } else if entry.stopped {
                    Text("已停止")
                } else if let code = entry.exitCode {
                    Text("結束碼 " + String(code))
                } else {
                    Text("已結束")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}
```

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。