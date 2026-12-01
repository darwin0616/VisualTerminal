上一步你在 `Blocks.swift` 加上了目錄拼塊，驗收全部通過。這一步讓工作區真正用上它們：**只修改 `WorkspaceModel.swift`**，其他檔案不要動（畫面下一步再做）。

## 一、核心 API（已寫好，不要自己實作）
```swift
// 模組 VisualTerminalCore
/// 終端機工作階段：記住目前位置，讓 cd 的效果延續到之後的指令。本身也符合 CommandRunner。
public final class ShellSession: CommandRunner {
    /// 連線後建立：先執行一次 pwd 取得家目錄，目前位置從家目錄開始。失敗時丟出錯誤。
    public static func start(_ runner: any CommandRunner) async throws -> ShellSession
    public let home: String                 // 例如 /home/tester
    public var cwd: String { get }          // 目前位置（完整路徑）
    public var displayCwd: String { get }   // 顯示用：家目錄縮寫成 ~，例如 ~、~/dir1、/etc
    public func display(_ path: String) -> String   // 任一路徑的顯示用寫法
    /// 在目前位置執行指令（用法和 CommandRunner.run 相同）
    public func run(_ command: String) -> AsyncThrowingStream<SSHOutput, Error>
    /// cd：成功回傳新的完整路徑；目錄不存在等情況丟出錯誤（localizedDescription 是中文，例如「無法切換到 /nope：No such file or directory」）
    public func changeDirectory(_ target: DirectoryTarget) async throws -> String
    /// pushd / popd：成功回傳目錄堆疊（完整路徑，目前位置在最前面）；popd 時堆疊是空的會丟出錯誤
    public func pushDirectory(_ path: String) async throws -> [String]
    public func popDirectory() async throws -> [String]
}
```

## 二、LogEntry 新增一個欄位
```swift
var directory = ""    // 執行這一筆時的目前位置（顯示用寫法，例如 ~ 或 /etc），用來像終端機一樣顯示「~ $ ls」
```
其他欄位不變。`init(command:)` 保留，另外新增 `init(command: String, directory: String)`。

## 三、WorkspaceModel 的修改
保留原本的 `connection`、`blocks`、`containers`、`log`、`isRunning`、`add`、`remove`、`move`、`stop`、`clearLog`、輸出截斷等行為，只做下列修改：

1. **工作階段**
   ```swift
   private(set) var shell: ShellSession?
   var cwdDisplay: String { shell?.displayCwd ?? "~" }   // 給工具列顯示「目前位置」
   var startError: String?
   func start() async
   ```
   `start()`：`shell = try await ShellSession.start(connection)`；失敗時把 `error.localizedDescription` 存到 `startError`。接著呼叫 `loadContainers()`。（畫面下一步會改成在出現時呼叫 `start()` 取代 `loadContainers()`。）

2. **指令預覽**：`command` 改成 `pipelineDisplay(blocks)`（目錄操作也看得到等效指令）。新增
   ```swift
   var canRun: Bool   // shell != nil、沒有正在執行、而且 pipelineAction(blocks) 或 pipelineCommand(blocks) 不是 nil
   ```

3. **加入拼塊 `add(_:)`**：
   - `kind.isNavigation` 或 `kind.isWrite`：整條管線換成只有這一塊（`blocks = [Block(kind: kind)]`）。
   - 其他資料來源（`isSource`）：如果第一塊是資料來源、目錄操作或寫入拼塊 → 整條換成只有這一塊；否則插在最前面。
   - 過濾（`.filter` 類）：如果第一塊是目錄操作或寫入拼塊 → 不加入（直接 return）；否則加在最後面。

4. **寫入確認**
   ```swift
   var pendingConfirmation: String?   // 等待使用者確認的指令；畫面會顯示確認對話框
   func confirmRun()                  // 使用者按「執行」：清掉 pendingConfirmation 並真的執行
   func cancelConfirmation()          // 使用者按「取消」：清掉 pendingConfirmation，不執行、不加紀錄
   ```

5. **執行 `run()`**（`canRun` 為 false 時直接 return）：
   - **目錄操作**（`pipelineAction(blocks)` 不是 nil）：新增一筆 `LogEntry(command: pipelineDisplay(blocks)!, directory: 執行前的 cwdDisplay)`，在 Task 中執行：
     - `.cd(t)` → `changeDirectory(t)`；成功時 output 是 `"目前位置：" + shell.display(新路徑) + "\n"`。
     - `.pushd(p)` → `pushDirectory(p)`；`.popd` → `popDirectory()`；成功時 output 是堆疊的每個路徑用 `shell.display` 轉換後以一個空白連接，最後加 `"\n"`（和 bash 相同，例如 `/proc /lib /bin`）。
     - 成功時 exitCode = 0；失敗時 output 是 `error.localizedDescription + "\n"`、exitCode = 1。
     - 結束時 running = false、isRunning = false。
   - **寫入拼塊**（第一塊 `isWrite`）且還沒確認：設定 `pendingConfirmation = pipelineCommand(blocks)` 後 return，不執行、不加紀錄。`confirmRun()` 會用同一條指令真的執行。
   - **一般指令**：和原本相同，但改用 `shell.run(cmd)` 執行（會在目前位置執行），`LogEntry` 要記下 `directory: cwdDisplay`。
   建議把「真的執行一條 shell 指令」抽成一個 private 函式，`run()` 與 `confirmRun()` 共用。

6. `loadContainers()` 維持用 `connection.runCollecting`（不受目前位置影響）。

## 四、我會怎麼驗收
用程式建立 `WorkspaceModel`（接上測試伺服器），依序用拼塊做完第 8 章 18 題（第 14、16、17 題會先出現 `pendingConfirmation` 再呼叫 `confirmRun()`），比對每一筆紀錄的 command、directory、output、exitCode，並檢查伺服器上的實際結果；另外測試取消確認、cd 失敗、popd 空堆疊、加入拼塊的規則與停止執行。

請輸出完整的 `WorkspaceModel.swift`，前一行寫 `// File: WorkspaceModel.swift`。
