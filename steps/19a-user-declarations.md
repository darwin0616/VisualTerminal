請替 VisualTerminal 新增 2 種拼塊的**宣告**（第 27 章 introduction to users 用），並替「登入的使用者」加上一個選項。這一步**只修改這 2 個檔案**：`BlockKind.swift`、`BlockOptions.swift`。指令、畫面之後的步驟再做（其他檔案的 `switch` 已經有暫時的 `default`）。其他檔案都不要動，也不要輸出。

原本的程式碼（8 個分類、63 種拼塊、所有屬性、所有選項、所有註解）一律**保持原樣**，只做下面寫到的修改。

## 一、BlockKind.swift
1. 新增 2 個 case（加在 `case changeMode, runScript` 的下一行）：
```swift
case userIdentity, addUser
```

| case | category | isSource | isWrite | title | symbol | summary |
|---|---|---|---|---|---|---|
| `userIdentity` | `.source` | true | false | 我的帳號 | `person.crop.circle` | 顯示自己的帳號名稱（whoami），或帳號的編號與群組（id） |
| `addUser` | `.source` | true | **true** | 新增帳號（useradd） | `person.badge.plus` | 在伺服器上新增一個帳號（需要 root 權限，一般帳號會失敗） |

   - `category`、`title`、`symbol`、`summary` 這 4 個 `switch` 各加上 2 個新的 case。
   - `isSource` 的清單（`.editFile, .changeMode, .runScript` 那一行）最後加上 `.userIdentity, .addUser`。
   - `isWrite` 的清單（`.editFile, .changeMode` 那一行）最後加上 `.addUser`。
   - 其他屬性（`isNavigation`、`isTerminal`、`isSession`、`isAlone`、`isConnector`、`acceptsEmbedded`）不用改。

2. 原本的 `onlineUsers` 要多一個 `w` 選項，所以改 2 個文字（其他不變）：
   - title：`登入的使用者（who）` 改成 `登入的使用者`
   - summary：改成 `列出目前登入這台伺服器的使用者（who），或加上他們正在執行的指令（w）`

## 二、BlockOptions.swift
在檔案最後新增 2 個 enum，寫法和檔案裡的 `ScriptMode` 相同（`String, CaseIterable, Identifiable, Sendable`，有 `id` 與 `title`）：

| enum | case 與 title（依順序） |
|---|---|
| `IdentityTool` | `whoami` 帳號名稱（whoami）；`id` 編號與群組（id） |
| `UsersTool` | `who` 登入的使用者（who）；`w` 加上正在執行的指令（w） |

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
