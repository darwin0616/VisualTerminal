【回饋】實際在畫面上操作課本第 12 章時發現一個問題，請修正。**只修改 `OutputLogView.swift`**，其他檔案不要動。

## 問題
輸出紀錄只在「最後一筆的輸出文字」改變時才自動捲到最下面（`.onChange(of: model.log.last?.output)`）。下面這些情況都不會捲動，最新的內容會被切在畫面外：

1. 連續執行兩個**沒有輸出**的指令（例如 `unalias city` 之後執行 `alias`）：兩筆的輸出都是空字串，值沒有改變，新的一筆看不到。
2. 指令結束時多出的「結束碼 0」那一行（`running` 從 true 變成 false，輸出文字沒變）。
3. 執行中出現的輸入欄（`model.acceptsInput` 變成 true，例如 `rm -i` 詢問時）。

## 要求
- 以上 3 種情況，以及原本的「輸出文字改變」，都要捲到最後一筆的最下面（`anchor: .bottom`）。
- 建議做法：另外監看最後一筆的 `id`、最後一筆的 `running`、`model.acceptsInput`，和原本一樣呼叫 `proxy.scrollTo(last.id, anchor: .bottom)`；可以把捲動寫成一個小函式共用。`LogEntry` 不一定是 Equatable，請監看這些個別的值，不要監看整個 `LogEntry`。
- 其他畫面（包括輸入欄、提示字元）都不要改。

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

    @State private var answer = ""
    @FocusState private var answerFocused: Bool

    private var promptText: AttributedString {
        var result = AttributedString()
        if !entry.directory.isEmpty {
            var dir = AttributedString(entry.directory + " ")
            dir.foregroundColor = .secondary
            result.append(dir)
        }
        var cmd = AttributedString("$ " + entry.command)
        cmd.foregroundColor = .green
        result.append(cmd)
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ScrollView(.horizontal, showsIndicators: false) {
                Text(promptText)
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
            if entry.running && model.acceptsInput {
                HStack(spacing: 6) {
                    Text(">")
                        .font(.system(.callout, design: .monospaced))
                        .foregroundStyle(.green)
                    TextField("輸入回答，例如 y，按 Return 送出", text: $answer)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.callout, design: .monospaced))
                        .frame(maxWidth: 320)
                        .focused($answerFocused)
                        .onSubmit(sendAnswer)
                        .accessibilityIdentifier("inputField")
                    Button("送出", action: sendAnswer)
                        .controlSize(.small)
                    Button("結束輸入（Ctrl-D）") { model.endInput() }
                        .controlSize(.small)
                }
                .onAppear { answerFocused = true }
            }
        }
    }

    private func sendAnswer() {
        model.sendInput(answer)
        answer = ""
        answerFocused = true
    }
}
```

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。