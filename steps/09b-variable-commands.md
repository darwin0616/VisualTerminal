請替 VisualTerminal 的「變數」「變數清單」「子 shell」拼塊加上欄位與指令，並讓「輸入文字」可以代入變數（第 14 章用）。**只修改這 2 個檔案**：`Block.swift`、`BlockCommand.swift`，其他檔案都不要動，也不要輸出。沒有提到的程式碼一律保持原樣。

核心已經有這 2 個函式可以用：
- `ShellSession.isValidVariableName(_ name: String) -> Bool`
- `ShellQuote.expanding(_ s: String) -> String`：用雙引號包起來，`$NAME`、`${NAME}` 由 shell 代入，其他字元都照原樣。例如 `Hello $USER` → `"Hello $USER"`（結果包含雙引號）。

## 一、Block.swift
1. 在 `var seconds = 5 …` 的下一行新增欄位：
```swift
var expandVariables = false        // 輸入文字、變數的值：代入變數（雙引號，$NAME 換成值）
var variableMode: VariableMode = .set
var variableName = ""
var variableValue = ""
var exportVariable = false         // 設定變數時同時匯出（export x=…）
var variableScope: VariableScope = .all
```
2. `heredocTrailer` 的第一個 guard 改成 `guard kind == .text, !expandVariables else { return nil }`。

其他都不改。

## 二、BlockCommand.swift
1. `case .text`：
   - 條件 `if !trimmed.contains("\n")` 改成 `if expandVariables || !trimmed.contains("\n")`。
   - 該分支最後的 `ShellQuote.quote(trimmed)` 改成：`expandVariables` 是 true 時用 `ShellQuote.expanding(trimmed)`，否則維持 `ShellQuote.quote(trimmed)`。
   - `-n`、`-e`、`/bin/echo` 的處理不變。
2. `switch kind` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」），把註解和 `default` 整段拿掉，換成：
   - `case .variable`：`variableName` 去掉前後空白得到 `name`，`ShellSession.isValidVariableName(name)` 是 false 時回傳 nil。再依 `variableMode`：
     - `.set`：`variableValue` 含有換行（`"\n"`）時回傳 nil。值**不要**去掉前後空白，也可以是空字串。回傳 `(exportVariable ? "export " : "") + name + "=" + 值`，其中「值」在 `expandVariables` 是 true 時是 `ShellQuote.expanding(variableValue)`，否則是 `ShellQuote.quote(variableValue)`。
     - `.export`：`"export " + name`
     - `.unset`：`"unset " + name`
   - `case .listVariables`：`variableScope` 是 `.all` 時回傳 `"set"`，`.exported` 時回傳 `"env"`。
   - `case .childShell`：回傳 `"bash"`。

例子：`answer=42`、`export var2=2`、`MyLANG="$LANG"`、`PS1='\t \u@\h \W$ '`、`unset answer`、`echo "Hello $USER"`。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`。
