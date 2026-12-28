請替 VisualTerminal 第 27 章的拼塊加上設定畫面。前兩步已經做好宣告與欄位：`userIdentity`（我的帳號，欄位 `identityTool: IdentityTool`、`userName`）、`addUser`（新增帳號，欄位 `userName`），原本的 `onlineUsers`（登入的使用者）多了 `usersTool: UsersTool`（`who`、`w`）。三個 enum 都有 `title`。**只修改 `BlockControls.swift` 這 1 個檔案**，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解）一律保持原樣。

1. 原本的 `case .onlineUsers:` 整段換成（說明文字保留，前面加上選擇器）：
```swift
        case .onlineUsers:
            Picker("指令", selection: binding(\.usersTool)) {
                ForEach(UsersTool.allCases, id: \.self) { tool in
                    Text(tool.title).tag(tool)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("usersToolPicker")
            Text("只有用終端機登入的才會列出；這個 App 的一般指令不算登入，「終端機裝置」拼塊才算。")
                .font(.caption)
                .foregroundStyle(.secondary)
```
2. 檔案裡有一段暫時的寫法（`// 【Claude 暫時】第 27 章的新拼塊還沒有畫面…` 加上 `default: EmptyView()`），把這 3 行**整段刪掉**，換成下面 2 個 case：
```swift
        case .userIdentity:
            Picker("顯示", selection: binding(\.identityTool)) {
                ForEach(IdentityTool.allCases, id: \.self) { tool in
                    Text(tool.title).tag(tool)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("identityToolPicker")
            if block.identityTool == .id {
                TextField("帳號名稱（空白是自己），例如 valentina", text: binding(\.userName))
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("userNameField")
                Text("uid 是帳號的編號，gid 是主要群組，groups 是所有所屬的群組。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .addUser:
            TextField("帳號名稱，例如 valentina", text: binding(\.userName))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("userNameField")
            Text("只能用小寫英文字母、數字、_ 與 -。新增帳號需要 root 權限，一般帳號執行會失敗（Permission denied）。")
                .font(.caption)
                .foregroundStyle(.secondary)
```

請輸出完整的 1 個檔案，前一行寫 `// File: BlockControls.swift`（檔案內容裡不要再重複這一行）。
