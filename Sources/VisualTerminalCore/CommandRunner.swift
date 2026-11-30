import Foundation

/// 執行一行 shell 指令的地方：遠端伺服器（SSHConnection）或這台 Mac（LocalShell）。
/// 拼塊組出的指令字串相同，只是交給不同的 shell 執行。
public protocol CommandRunner: AnyObject, Sendable {
    /// 顯示用名稱，例如「tester@192.168.10.110」或「這台 Mac（ruankaiyan）」
    var displayName: String { get }
    /// 執行一行指令：逐段收到 stdout / stderr，最後收到結束碼。取消迭代的 Task 會停止指令。
    func run(_ command: String) -> AsyncThrowingStream<SSHOutput, Error>
    func close() async
}

extension CommandRunner {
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
