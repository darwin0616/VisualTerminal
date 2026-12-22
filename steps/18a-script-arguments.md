VisualTerminal 的「執行 script」拼塊（`.runScript`）要能傳參數給 script（第 25 章 scripting parameters：`$1`、`$2`…），執行時也要能用鍵盤回答 script 裡的 `read`。參數用拼塊原本就有的 `paths` 清單（和檔案拼塊相同：可以用萬用字元，有空白的會加引號）。**只修改這 2 個檔案**：`Block.swift`、`BlockCommand.swift`（執行時輸入回答在下一步處理），其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

## 一、Block.swift
`usesWildcards` 回傳 true 的清單最後（`.changeMode` 的後面）加上 `.runScript`。

## 二、BlockCommand.swift
`case .runScript:` 整段換成下面的寫法（原本的 5 種執行方式不變，只是在最後接上參數）：
```swift
        case .runScript:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty, !p.contains("\n") else { return nil }
            // 直接執行與 . 要有路徑（沒有 / 時加上 ./，課本的寫法）；- 開頭的檔名也加上 ./，才不會被當成選項
            let local = p.contains("/") ? p : "./" + p
            let safe = p.hasPrefix("-") ? "./" + p : p
            let base: String
            switch scriptMode {
            case .direct: base = ShellQuote.path(local)
            case .bash: base = "bash " + ShellQuote.path(safe)
            case .trace: base = "bash -x " + ShellQuote.path(safe)
            case .source: base = "source " + ShellQuote.path(safe)
            case .dot: base = ". " + ShellQuote.path(local)
            }
            // 參數（$1、$2…）：和檔案拼塊一樣可以用萬用字元；- 開頭的照原樣傳（script 自己處理選項，例如 getopts）
            let arguments = cleanedPaths.map { pathArgument($0) }
            return arguments.isEmpty ? base : base + " " + arguments.joined(separator: " ")
```

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
