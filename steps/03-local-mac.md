請替 VisualTerminal 加上「這台 Mac」：使用者不用輸入任何帳號密碼，點一下就能用拼塊操作**這台 Mac 自己的終端機（zsh）**。拼塊組出的指令和 SSH 時完全相同，只是交給本機的 zsh 執行。

## 一、新的核心 API（已經寫好並測試過，不要自己實作、不要修改）
模組 VisualTerminalCore 新增了兩樣東西：

```swift
/// 執行一行 shell 指令的地方。SSHConnection 和 LocalShell 都符合這個協定。
public protocol CommandRunner: AnyObject, Sendable {
    var displayName: String { get }          // SSH：「tester@192.168.10.110」；本機：「這台 Mac（使用者名稱）」
    func run(_ command: String) -> AsyncThrowingStream<SSHOutput, Error>   // 用法和 SSHConnection.run 完全相同
    func close() async
}
// runCollecting(_:) 也一樣可以用（協定的 extension 提供）：
// let (out, err, code) = try await runner.runCollecting("uname -a")

/// 在這台 Mac 上用 zsh 執行指令。建立後就能直接 run，不需要連線、不會丟出錯誤。
public final class LocalShell: CommandRunner {
    public init()
}
```

## 二、要修改的檔案（只改這四個，其他檔案不要動）

### 1. SessionModel.swift
- `var connection: SSHConnection?` 改成 `var connection: (any CommandRunner)?`。
- 新增 `func connectLocal()`（不是 async）：
  - `state == .connecting` 時直接 return。
  - 設定 `connection = LocalShell()`、`errorMessage = nil`、`state = .connected`。
  - **不要**加進「最近的伺服器」，也不要改動 host、port、username、password。
- 原本的 `connect()`、`disconnect()`、指紋確認、最近的伺服器都維持原樣（`connect()` 裡把 `SSHConnection` 指定給 `connection` 照舊可以編譯）。

### 2. ConnectView.swift
在「連線」按鈕下方、「最近的伺服器」區塊**上方**加上「這台 Mac」區塊：
- 標題 `Text("這台 Mac")`（`.font(.headline)`，和「最近的伺服器」標題相同）。
- 一個按鈕，內容是 `HStack`：`Image(systemName: "desktopcomputer")`、`Text("在這台 Mac 上執行（zsh）")`、`Spacer()`、右邊次要顏色的小字 `Text("不需要密碼")`。寬度和最近的伺服器那一列相同（`.frame(maxWidth: 420, alignment: .leading)`），`.buttonStyle(.borderless)`。
- 點下去呼叫 `session.connectLocal()`。
- `state == .connecting` 時按鈕要 `.disabled`。
- 這個區塊**永遠顯示**（即使沒有最近的伺服器）。
- 加上 `.accessibilityIdentifier("localMacButton")`。

### 3. WorkspaceModel.swift
- `private let connection: SSHConnection` 與 `init(connection: SSHConnection)` 都改成 `any CommandRunner`。其他邏輯不要改。

### 4. WorkspaceView.swift
上一階段漏做了工具列，這次補上（選了「這台 Mac」之後才回得到連線畫面）：
- 整個畫面改成 `VStack(spacing: 0)`：最上面是工具列，下面是原本的 `HSplitView` 內容。
- 工具列是一個 `HStack`：
  - 左邊：圖示（本機用 `desktopcomputer`、SSH 用 `network`；判斷方式：`session.connection is LocalShell`）＋ `Text("已連線：\(displayName)")`，displayName 取自 `session.connection?.displayName ?? ""`。
  - `Spacer()`
  - 右邊：「中斷連線」按鈕，呼叫 `Task { await session.disconnect() }`。中斷前如果有指令正在執行，先呼叫 `model?.stop()`。加上 `.accessibilityIdentifier("disconnectButton")`。
  - `.padding(.horizontal)`、`.padding(.vertical, 8)`，下面接一條 `Divider()`。
- `WorkspaceModel(connection: conn)` 的建立方式不變（conn 現在是 `any CommandRunner`）。

## 三、驗收方式
我會：
1. 編譯整個 app。
2. 用單元測試式的工具建立 `SessionModel`，呼叫 `connectLocal()`，檢查 state、connection 型別、最近的伺服器沒有變動；再用同樣的 `WorkspaceModel` 在本機執行拼塊管線，比對輸出。
3. 用 UI 自動化：連線畫面點「這台 Mac」→ 進入工作區、工具列顯示「已連線：這台 Mac（…）」→ 執行「容器清單」→ 按「中斷連線」回到連線畫面；SSH 連線後工具列要顯示 `tester@127.0.0.1`。

請輸出四個完整檔案，每個檔案前一行寫 `// File: 檔名.swift`。
