import Foundation

/// 在這台 Mac 上用 zsh 執行指令。
///
/// - 用 `/bin/zsh -l -c`（登入 shell）：從 Finder 開啟的 app 環境很單純，PATH 沒有 Homebrew、Docker Desktop；
///   登入 shell 會讀 ~/.zprofile，docker、brew 安裝的工具才找得到。
/// - 工作目錄是使用者的家目錄。
/// - 按停止時，連同管線中的所有子程式一起結束。
public final class LocalShell: CommandRunner, @unchecked Sendable {
    public let shellPath: String
    /// 執行時的基本環境變數；預設是 app 本身的環境（測試時可以換成 Finder 開啟時那種單純的環境）
    let baseEnvironment: [String: String]
    public var displayName: String { "這台 Mac（\(NSUserName())）" }

    public init(shellPath: String = "/bin/zsh") {
        self.shellPath = shellPath
        self.baseEnvironment = ProcessInfo.processInfo.environment
    }

    init(shellPath: String = "/bin/zsh", baseEnvironment: [String: String]) {
        self.shellPath = shellPath
        self.baseEnvironment = baseEnvironment
    }

    public func run(_ command: String) -> AsyncThrowingStream<SSHOutput, Error> {
        run(command, inputStream: nil)
    }

    /// 執行並保持鍵盤輸入開啟，見 `CommandRunner.run(_:input:)`
    public func run(_ command: String, input: AsyncStream<String>) -> AsyncThrowingStream<SSHOutput, Error> {
        run(command, inputStream: input)
    }

    private func run(_ command: String, inputStream: AsyncStream<String>?) -> AsyncThrowingStream<SSHOutput, Error> {
        AsyncThrowingStream { continuation in
            let p = Process()
            p.executableURL = URL(fileURLWithPath: shellPath)
            p.arguments = ["-l", "-c", command]
            p.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
            var env = baseEnvironment
            env["TERM"] = "dumb"          // 避免指令輸出顏色控制碼
            env["LANG"] = env["LANG"] ?? "zh_TW.UTF-8"
            p.environment = env
            let stdin = inputStream.map { _ in Pipe() }
            p.standardInput = stdin ?? FileHandle.nullDevice
            let out = Pipe(), err = Pipe()
            p.standardOutput = out
            p.standardError = err

            let state = State()
            let done = DispatchGroup()
            for (handle, isErr) in [(out.fileHandleForReading, false), (err.fileHandleForReading, true)] {
                done.enter()
                handle.readabilityHandler = { h in
                    let data = h.availableData
                    if data.isEmpty {
                        h.readabilityHandler = nil
                        done.leave()
                        return
                    }
                    let text = String(decoding: data, as: UTF8.self)
                    continuation.yield(isErr ? .stderr(text) : .stdout(text))
                }
            }
            done.enter()
            p.terminationHandler = { _ in done.leave() }
            var inputTask: Task<Void, Never>?
            if let stdin, let inputStream {
                let writer = stdin.fileHandleForWriting
                // 指令先結束時寫入會失敗：不要讓 SIGPIPE 結束整個 app，改成回傳錯誤
                _ = fcntl(writer.fileDescriptor, F_SETNOSIGPIPE, 1)
                inputTask = Task {
                    for await text in inputStream {
                        do { try writer.write(contentsOf: Data(text.utf8)) } catch { break }
                    }
                    try? writer.close()
                }
            }
            done.notify(queue: .global()) {
                inputTask?.cancel()
                if !state.cancelled { continuation.yield(.exit(p.terminationStatus)) }
                continuation.finish()
            }
            continuation.onTermination = { reason in
                guard case .cancelled = reason else { return }
                state.cancelled = true
                Self.terminateTree(of: p)
            }
            do {
                try p.run()
            } catch {
                out.fileHandleForReading.readabilityHandler = nil
                err.fileHandleForReading.readabilityHandler = nil
                continuation.finish(throwing: error)
            }
        }
    }

    public func close() async {}

    /// 結束 zsh 以及它啟動的所有子程式（管線中的每一段）
    static func terminateTree(of p: Process) {
        guard p.isRunning else { return }
        let pid = p.processIdentifier
        for child in childPIDs(of: pid) { kill(child, SIGTERM) }
        p.terminate()
    }

    static func childPIDs(of parent: pid_t) -> [pid_t] {
        var result: [pid_t] = []
        var queue = [parent]
        while let pid = queue.popLast() {
            let count = proc_listchildpids(pid, nil, 0)
            guard count > 0 else { continue }
            var pids = [pid_t](repeating: 0, count: Int(count) * 2)
            let n = proc_listchildpids(pid, &pids, Int32(pids.count * MemoryLayout<pid_t>.size))
            let children = pids.prefix(Int(max(n, 0))).filter { $0 > 0 }
            result.append(contentsOf: children)
            queue.append(contentsOf: children)
        }
        return result
    }

    final class State: @unchecked Sendable {
        private let lock = NSLock()
        private var _cancelled = false
        var cancelled: Bool {
            get { lock.withLock { _cancelled } }
            set { lock.withLock { _cancelled = newValue } }
        }
    }
}
