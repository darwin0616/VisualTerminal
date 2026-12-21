VisualTerminal 新增了 2 種拼塊：`changeMode`（變更權限，chmod）與 `runScript`（執行 script），以及選項 `ModeWho`（有 `letter`）、`ModeOperation`（有 `symbol`）、`ScriptMode`（`direct`、`bash`、`trace`、`source`、`dot`），都已經宣告好。**只修改這 2 個檔案**：`Block.swift`、`BlockCommand.swift`，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

## 一、Block.swift
1. 在 `var substituteNew = ""` 的下一行新增欄位（每行後面的註解照抄）：
```swift
    var modeWho: ModeWho = .unspecified        // 變更權限：誰（u g o a；不指定時依 umask）
    var modeOperation: ModeOperation = .add    // 變更權限：加上、拿掉或設成
    var modeRead = false                       // 變更權限：讀取（r）
    var modeWrite = false                      // 變更權限：寫入（w）
    var modeExecute = true                     // 變更權限：執行（x）
    var scriptMode: ScriptMode = .direct       // 執行 script：執行方式
```
2. `usesWildcards` 回傳 true 的清單最後（`.editFile` 的後面）加上 `.changeMode`。

## 二、BlockCommand.swift
在 `command(embedding:)` 的 `switch kind` 裡，把檔案最後暫時的 `default:`（標了【Claude 暫時】的那 2 行）換成下面 2 個 case（`runScript` 用的是原本就有的 `path` 欄位）：
```swift
        case .changeMode:
            let cleaned = cleanedPaths
            guard !cleaned.isEmpty else { return nil }
            let permissions = (modeRead ? "r" : "") + (modeWrite ? "w" : "") + (modeExecute ? "x" : "")
            // 加上、拿掉至少要選一種；設成（=）可以都不選（拿掉全部）
            guard !permissions.isEmpty || modeOperation == .assign else { return nil }
            var cmd = "chmod " + modeWho.letter + modeOperation.symbol + permissions
            if cleaned.contains(where: { $0.hasPrefix("-") }) { cmd += " --" }
            cmd += " " + cleaned.map { pathArgument($0) }.joined(separator: " ")
            return cmd
        case .runScript:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty, !p.contains("\n") else { return nil }
            // 直接執行與 . 要有路徑（沒有 / 時加上 ./，課本的寫法）；- 開頭的檔名也加上 ./，才不會被當成選項
            let local = p.contains("/") ? p : "./" + p
            let safe = p.hasPrefix("-") ? "./" + p : p
            switch scriptMode {
            case .direct: return ShellQuote.path(local)
            case .bash: return "bash " + ShellQuote.path(safe)
            case .trace: return "bash -x " + ShellQuote.path(safe)
            case .source: return "source " + ShellQuote.path(safe)
            case .dot: return ". " + ShellQuote.path(local)
            }
```
（`pathArgument`、`cleanedPaths` 原本就有。）

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
