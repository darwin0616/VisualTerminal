請替 VisualTerminal 第 27 章的拼塊加上欄位與指令。上一步已經在 `BlockKind.swift` 宣告了 `userIdentity`（我的帳號）、`addUser`（新增帳號），在 `BlockOptions.swift` 宣告了 `IdentityTool`（`whoami`、`id`）與 `UsersTool`（`who`、`w`）。**只修改這 2 個檔案**：`Block.swift`、`BlockCommand.swift`，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

核心已經有 `ShellQuote.isValidUserName(_:) -> Bool`（小寫英文字母或 `_` 開頭，之後是小寫英文字母、數字、`_`、`-`，最多 32 個字；符合時不用加引號，也不會是 `-` 開頭）。

## 一、Block.swift
在 `var scriptMode: ScriptMode = .direct …` 的下一行新增：
```swift
var identityTool: IdentityTool = .whoami   // 我的帳號：whoami 或 id
var usersTool: UsersTool = .who            // 登入的使用者：who 或 w
var userName = ""                          // 我的帳號（id）與新增帳號：帳號名稱
```

## 二、BlockCommand.swift
1. 原本的
```swift
        case .onlineUsers:
            return "who"
```
換成
```swift
        case .onlineUsers:
            switch usersTool {
            case .who: return "who"
            case .w: return "w"
            }
```
2. 檔案裡有一段暫時的寫法（`// 【Claude 暫時】第 27 章的新拼塊還沒有指令…` 加上 `default: return nil`），把這 3 行**整段刪掉**，換成下面 2 個 case：
```swift
        case .userIdentity:
            switch identityTool {
            case .whoami:
                return "whoami"
            case .id:
                // 帳號名稱空白：顯示自己；有寫：顯示那個帳號（不存在時 id 會說 no such user）
                let name = userName.trimmingCharacters(in: .whitespaces)
                if name.isEmpty { return "id" }
                guard ShellQuote.isValidUserName(name) else { return nil }
                return "id " + name
            }
        case .addUser:
            let name = userName.trimmingCharacters(in: .whitespaces)
            guard ShellQuote.isValidUserName(name) else { return nil }
            // 一般帳號的 PATH 沒有 /usr/sbin（課本：useradd: command not found），所以寫完整路徑
            return "/usr/sbin/useradd " + name
```

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
