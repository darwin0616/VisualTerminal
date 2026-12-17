請替 VisualTerminal 的「檢查變數」拼塊加上欄位與操作，並讓 4 種拼塊可以接收內嵌的參數（第 15 章用）。**只修改這 2 個檔案**：`Block.swift`、`BlockCommand.swift`，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解）一律保持原樣。

## 一、Block.swift
1. 在 `var variableScope: VariableScope = .all` 的下一行新增：
```swift
var nounsetOn = true               // 檢查變數：true 是 set -u、false 是 set +u
```
2. `directoryAction` 的 `case .traceExpansion:` 之後加：`case .unboundCheck:` 回傳 `.nounset(nounsetOn)`。
3. `displayCommand` 的 `case .traceExpansion:` 之後加：`case .unboundCheck:` 回傳 `nounsetOn ? "set -u" : "set +u"`。

## 二、BlockCommand.swift
原本的 `var command: String? { switch kind { … } }` 改成：
```swift
var command: String? { command(embedding: nil) }

/// argument 是內嵌的參數，例如 `$(which passwd)`：照原樣接在指令最後（不加引號）；nil 是沒有內嵌
func command(embedding argument: String?) -> String? {
    if argument != nil, !kind.acceptsEmbedded { return nil }
    let embedded = argument.map { " " + $0 } ?? ""
    switch kind {
    …（原本的全部分支）
    }
}
```
只有下面 4 種拼塊的分支要改，`embedded` 是空字串時結果必須和原本完全相同：

1. `case .listDirectory`：最後回傳 `cmd + embedded`。
2. `case .readFile`：`guard !cleaned.isEmpty else { return nil }` 改成 `guard !cleaned.isEmpty || argument != nil else { return nil }`；最後回傳 `cmd + embedded`。
3. `case .fileType`：guard 同上修改；`cmd += " " + cleaned…` 那一行只在 `cleaned` 不是空的時候執行；最後回傳 `cmd + embedded`。
4. `case .text`：
   - `guard !trimmed.isEmpty else { return nil }` 改成 `guard !trimmed.isEmpty || argument != nil else { return nil }`。
   - echo 的分支：`trimmed` 是空的時候回傳 `cmd + embedded`（例如 `echo $(cd /var ; ls)`），否則回傳 `cmd + " " + quoted + embedded`。
   - 多行（heredoc）的分支：`argument` 不是 nil 時回傳 nil，否則和原本相同。

`switch` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」），把註解和 `default` 整段拿掉，改成：`case .embed, .unboundCheck:` 回傳 nil。

例子：`ls -l $(which passwd)`、`echo 'Today: ' $(…)`、`file $(which passwd)`、`cat a.txt $(…)`。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
