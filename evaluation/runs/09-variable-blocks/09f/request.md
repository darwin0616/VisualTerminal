請讓 VisualTerminal 的輸出紀錄顯示自訂的提示字元（第 14 章的 PS1）。**只修改 `OutputLogView.swift`**，其他檔案都不要動，也不要輸出。沒有提到的程式碼一律保持原樣。

`LogEntry` 已經有 `prompt: String?`：設定過 PS1 時是展開後的提示字元，例如 `09:30:12 tester@web ~$ `（最後通常已經有 `$` 和空白）；沒設定過時是 nil。

## 1. `LogEntryView` 的 `promptText`
- `entry.prompt` 不是 nil 時：先放提示字元（`AttributedString(prompt)`，顏色 `.secondary`），再放 `entry.command`（顏色 `.green`）。**不要**再加目錄，也**不要再加 `"$ "`**。
- `entry.prompt` 是 nil 時：和原本完全相同（目錄＋`"$ "`＋指令）。

## 2. 輸入欄的提示文字
`TextField("輸入回答，例如 y，按 Return 送出", …)` 的文字改成 `"輸入回答或指令，按 Return 送出"`。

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
                .onChange(of: model.log.last?.id) { _, _ in scrollToLast(proxy) }
                .onChange(of: model.log.last?.output) { _, _ in scrollToLast(proxy) }
                .onChange(of: model.log.last?.running) { _, _ in scrollToLast(proxy) }
                .onChange(of: model.acceptsInput) { _, _ in scrollToLast(proxy) }
            }
        }
        .padding()
        .background(Color(red: 0.13, green: 0.13, blue: 0.15))
        .foregroundStyle(.white)
    }

    private func scrollToLast(_ proxy: ScrollViewProxy) {
        if let last = model.log.last {
            proxy.scrollTo(last.id, anchor: .bottom)
        }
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
                    Text(entry.background ? "背景執行中…" : "執行中…")
                    Button("停止") {
                        if entry.background {
                            model.stopBackground(entry.id)
                        } else {
                            model.stop()
                        }
                    }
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
            if entry.running && !entry.background && model.acceptsInput {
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