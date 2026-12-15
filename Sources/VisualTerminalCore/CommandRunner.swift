import Foundation

/// 執行一行 shell 指令的地方：遠端伺服器（SSHConnection）或這台 Mac（LocalShell）。
/// 拼塊組出的指令字串相同，只是交給不同的 shell 執行。
public protocol CommandRunner: AnyObject, Sendable {
    /// 顯示用名稱，例如「tester@192.168.10.110」或「這台 Mac（ruankaiyan）」
    var displayName: String { get }
    /// 執行一行指令：逐段收到 stdout / stderr，最後收到結束碼。取消迭代的 Task 會停止指令。
    func run(_ command: String) -> AsyncThrowingStream<SSHOutput, Error>
    func close() async
    /// 在終端機裝置（pty）裡執行：`tty`、`who am i` 才有結果，其他終端機可以用 `echo … > /dev/pts/N` 把文字送過來。
    /// 輸出只有 stdout（pty 會把 stderr 合併進來），換行是 `\n`。鍵盤輸入保持開啟，按停止才結束。
    func runInTerminal(_ command: String) -> AsyncThrowingStream<SSHOutput, Error>
    /// 執行並保持鍵盤輸入開啟：`input` 的每段文字依序送到指令的 stdin（例如回答 rm -i 的「y\n」），
    /// `input` 結束時送出 EOF（像按 Ctrl-D）。指令先結束的話，之後的輸入就丟掉。
    func run(_ command: String, input: AsyncStream<String>) -> AsyncThrowingStream<SSHOutput, Error>
}

extension CommandRunner {
    /// 預設：不支援終端機裝置的連線（這台 Mac）照一般方式執行
    public func runInTerminal(_ command: String) -> AsyncThrowingStream<SSHOutput, Error> { run(command) }

    /// 執行並收集全部輸出（簡單查詢用）
    public func runCollecting(_ command: String) async throws -> (stdout: String, stderr: String, exitCode: Int32?) {
        var out = "", err = "", code: Int32?
        for try await event in run(command) {
            switch event {
            case .stdout(let s): out += s
            case .stderr(let s): err += s
            case .exit(let c): code = c
            }
        }
        return (out, err, code)
    }
}
