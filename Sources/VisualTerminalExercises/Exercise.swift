import Foundation
import VisualTerminalCore

/// 練習題的一個操作（之後由拼塊產生；目前由題目直接指定）
public indirect enum ExerciseStep: Sendable, CustomStringConvertible {
    case cd(DirectoryTarget)
    case pushd(String)
    case popd
    case run(String)
    /// 在「第二個終端機」開始執行、不等它結束（第 10 章第 10 題 tail -f）；之後的操作照常在第一個終端機進行
    case start(String)
    /// 在第二個終端機開始執行，而且有終端機裝置（pty）：`tty`、`who am i` 才有結果（第 11 章第 13 題）
    case startTerminal(String)
    /// 在第一個終端機執行；指令裡的 `{tty}` 換成第二個終端機的裝置（它輸出中第一個 /dev/ 開頭的行）
    case runWithSecondTTY(String)
    /// 停止第二個終端機（像按 Ctrl-C），它到目前為止的輸出記在這一步
    case stop
    /// 建立別名（由工作階段記住，之後的指令都有效）
    case alias(String, String)
    /// 移除別名
    case unalias(String)
    /// set -x（true）／set +x（false）
    case trace(Bool)
    /// set -u（true）／set +u（false）
    case nounset(Bool)
    /// set -o noclobber（true）／set +o noclobber（false）
    case noclobber(Bool)
    /// history（nil：全部）或 history 5：列出這一章執行過的指令（第 16 章，由練習框架記住）
    case history(Int?)
    /// 重複執行：!!、!55、!e、!?42
    case again(HistoryEvent)
    /// 執行時保持鍵盤輸入開啟，送出 input（例如回答 rm -i 的 "y\n"）後送 EOF
    case runWithInput(String, input: String)
    /// 一行多個指令（; && ||）：整行交給 shell，cd 的效果會留到下一個操作（第 13 章）
    case line(String)
    /// 設定、匯出或移除變數（可以是一行多個指令）：names 的值會留到之後的操作（第 14 章）
    case variables(String, names: [String])
    /// source 一個 script（第 23 章）：script 設定、改變或移除的變數會留到之後的操作，cd 的效果也會留下來
    case source(String)
    /// 在背景執行（指令後面的 &）：不等它結束，之後的操作照常進行；這一章結束時停止
    case background(String)
    /// 預期會失敗的操作（例如一般使用者 cd /root）：失敗或非 0 結束碼不算錯，由題目的檢查判斷
    case mayFail(ExerciseStep)

    public var description: String {
        switch self {
        case .cd(let t):
            switch t {
            case .home: return "cd"
            case .parent: return "cd .."
            case .root: return "cd /"
            case .previous: return "cd -"
            case .path(let p): return "cd " + ShellQuote.path(p)
            }
        case .pushd(let p): return "pushd " + ShellQuote.path(p)
        case .popd: return "popd"
        case .run(let c), .line(let c), .variables(let c, _), .source(let c): return c
        case .background(let c): return c + " &"
        case .start(let c), .startTerminal(let c): return "［第二個終端機］" + c
        case .runWithSecondTTY(let c): return c.replacingOccurrences(of: "{tty}", with: "/dev/pts/N")
        case .stop: return "［第二個終端機］Ctrl-C"
        case .mayFail(let step): return step.description
        case .alias(let n, let v): return ShellAlias(name: n, value: v).definition
        case .unalias(let n): return "unalias " + n
        case .trace(let on): return on ? "set -x" : "set +x"
        case .nounset(let on): return on ? "set -u" : "set +u"
        case .noclobber(let on): return on ? "set -o noclobber" : "set +o noclobber"
        case .history(let n): return n.map { "history \($0)" } ?? "history"
        case .again(let event): return event.description
        case .runWithInput(let c, let input):
            return c + "［輸入 " + input.replacingOccurrences(of: "\n", with: "⏎") + "］"
        }
    }
}

/// 一個操作的結果
public struct StepResult: Sendable {
    public let step: ExerciseStep
    public var output = ""          // stdout 與 stderr 依序接在一起
    public var exitCode: Int32?
    public var stack: [String]?     // pushd / popd 之後的目錄堆疊
    public var error: String?       // cd 失敗等
    public var cwdAfter = ""
    public var seconds = 0.0        // 這個操作花的時間

    public init(step: ExerciseStep, output: String = "", exitCode: Int32? = nil, stack: [String]? = nil,
                error: String? = nil, cwdAfter: String = "") {
        self.step = step; self.output = output; self.exitCode = exitCode; self.stack = stack
        self.error = error; self.cwdAfter = cwdAfter
    }
}

/// 檢查時可用的資料
public struct ExerciseContext: Sendable {
    public let session: ShellSession
    public let results: [StepResult]
    public init(session: ShellSession, results: [StepResult]) { self.session = session; self.results = results }
    public var home: String { session.home }
    /// 最後一個操作的輸出
    public var output: String { results.last?.output ?? "" }
    public var lines: [String] { output.split(separator: "\n").map(String.init) }

    /// 獨立驗證：不經過工作階段（不受目前位置影響），直接在伺服器上執行
    public func verify(_ command: String) async throws -> (stdout: String, exitCode: Int32?) {
        let r = try await session.runner.runCollecting(command)
        return (r.stdout, r.exitCode)
    }
}

public struct Exercise: Sendable {
    public let number: Int
    /// 題號的寫法（課本第 9 章有 3a～3d）；一般和 number 相同
    public internal(set) var label: String
    public let question: String        // 課本原文
    public let questionZh: String      // 中文
    public let bookSolution: String    // 課本解答
    public let steps: [ExerciseStep]
    public let note: String?           // 和課本不同的地方、拼塊要注意的事
    /// 回傳失敗原因；空陣列代表通過
    public let check: @Sendable (ExerciseContext) async throws -> [String]

    public init(_ number: Int, _ question: String, zh: String, book: String, steps: [ExerciseStep], note: String? = nil,
                check: @escaping @Sendable (ExerciseContext) async throws -> [String]) {
        self.number = number; self.label = String(number); self.question = question; self.questionZh = zh; self.bookSolution = book
        self.steps = steps; self.note = note; self.check = check
    }

    /// 題號有字母時（例如 "3a"）：number 取前面的數字
    public init(_ label: String, _ question: String, zh: String, book: String, steps: [ExerciseStep], note: String? = nil,
                check: @escaping @Sendable (ExerciseContext) async throws -> [String]) {
        self.init(Int(label.prefix { $0.isNumber }) ?? 0, question, zh: zh, book: book, steps: steps, note: note, check: check)
        self.label = label
    }
}

public struct ExerciseReport: Sendable {
    public let exercise: Exercise
    public let results: [StepResult]
    public let failures: [String]
    public var passed: Bool { failures.isEmpty }
}

public struct Chapter: Sendable {
    public let number: Int
    public let title: String
    /// 開始前準備練習環境（在家目錄執行）
    public let setup: String
    /// 結束後清理
    public let teardown: String
    public let exercises: [Exercise]

    public init(number: Int, title: String, setup: String, teardown: String, exercises: [Exercise]) {
        self.number = number; self.title = title; self.setup = setup; self.teardown = teardown; self.exercises = exercises
    }
}

/// 依序執行一章的練習（和課本一樣接續操作：上一題的目前位置會延續到下一題）
public func runChapter(_ chapter: Chapter, on runner: any CommandRunner,
                       onReport: (ExerciseReport) -> Void = { _ in }) async throws -> [ExerciseReport] {
    let prep = try await runner.runCollecting("cd && { " + chapter.setup + "; }")
    guard prep.exitCode == 0 else { throw ExerciseError.setupFailed(prep.stderr + prep.stdout) }
    let session = try await ShellSession.start(runner)
    var reports: [ExerciseReport] = []
    var background: [Task<Void, Never>] = []
    var second: (task: Task<Void, Never>, output: OutputBox)?

    var history = CommandHistory<ExerciseStep>()

    func perform(_ step: ExerciseStep, into r: inout StepResult) async throws {
        switch step {   // 和 bash 相同：!! 記下的是展開後的指令
        case .again, .mayFail: break
        default: history.add(step.description, item: step)
        }
        switch step {
        case .history(let n): r.output = history.listing(n); r.exitCode = 0
        case .again(let event):
            guard let found = history.find(event) else { r.error = "\(event): event not found"; return }
            if case .substitute = event {   // 取代後的指令照一般指令執行（也會記進歷史紀錄）
                guard let changed = event.applying(to: found.command) else { r.error = "\(event): substitution failed"; return }
                try await perform(.run(changed), into: &r)
            } else {
                try await perform(found.item, into: &r)
            }
        case .cd(let t): try await session.changeDirectory(t)
        case .pushd(let p): r.stack = try await session.pushDirectory(p).map(session.display)
        case .popd: r.stack = try await session.popDirectory().map(session.display)
        case .start(let c), .startTerminal(let c):
            let box = OutputBox()
            let terminal: Bool
            if case .startTerminal = step { terminal = true } else { terminal = false }
            let stream = terminal ? session.runInTerminal(c) : session.run(c)
            let task = Task {
                do { for try await e in stream { if case .stdout(let s) = e { box.append(s) }; if case .stderr(let s) = e { box.append(s) } } }
                catch {}
            }
            second = (task, box)
            // 等它開始輸出（tail -f 會先印出現有內容、tty 印出裝置），最多 5 秒
            for _ in 0..<50 where box.text.isEmpty { try await Task.sleep(for: .milliseconds(100)) }
        case .stop:
            guard let s = second else { r.error = "第二個終端機沒有在執行"; return }
            // 等新的輸出出現：至少 2 秒（Docker 的檔案系統上 tail -f 約每秒檢查一次），之後連續 0.5 秒沒變化就停，最多 5 秒
            var last = s.output.text, quiet = 0
            for i in 0..<50 where i < 20 || quiet < 5 {
                try await Task.sleep(for: .milliseconds(100))
                let now = s.output.text
                quiet = now == last ? quiet + 1 : 0; last = now
            }
            s.task.cancel()
            _ = await s.task.value
            r.output = s.output.text
            second = nil
        case .run(let c):
            try await runCommand(c, into: &r)
        case .line(let c):
            try await collect(session.runLine(c), into: &r)
        case .variables(let c, let names):
            try await collect(session.runLine(c, variables: names), into: &r)
        case .source(let c):
            try await collect(session.runLine(c, sourcing: true), into: &r)
        case .background(let c):
            let stream = session.run(c)
            background.append(Task { do { for try await _ in stream {} } catch {} })
            try await Task.sleep(for: .milliseconds(500))   // 等它在伺服器上開始
        case .runWithSecondTTY(let c):
            guard let s = second,
                  let tty = s.output.text.split(separator: "\n").first(where: { $0.hasPrefix("/dev/") }) else {
                r.error = "第二個終端機沒有顯示裝置名稱（先執行 tty）"; return
            }
            try await runCommand(c.replacingOccurrences(of: "{tty}", with: String(tty)), into: &r)
        case .alias(let n, let v):
            let res = try await session.defineAlias(n, v)
            r.output = res.stdout + res.stderr; r.exitCode = res.exitCode
        case .unalias(let n):
            let res = try await session.removeAlias(n)
            r.output = res.stdout + res.stderr; r.exitCode = res.exitCode
        case .trace(let on):
            session.setTrace(on)
        case .nounset(let on):
            session.setNounset(on)
        case .noclobber(let on):
            session.setNoclobber(on)
        case .runWithInput(let c, let input):
            let (stream, keys) = AsyncStream.makeStream(of: String.self)
            keys.yield(input)
            keys.finish()
            try await collect(session.run(c, input: stream), into: &r)
        case .mayFail(let inner):
            do { try await perform(inner, into: &r) } catch { r.error = nil; r.output += error.localizedDescription }
        }
    }

    func runCommand(_ c: String, into r: inout StepResult) async throws {
        try await collect(session.run(c), into: &r)
    }

    func collect(_ stream: AsyncThrowingStream<SSHOutput, Error>, into r: inout StepResult) async throws {
        for try await e in stream {
            switch e {
            case .stdout(let s), .stderr(let s): r.output += s
            case .exit(let code): r.exitCode = code
            }
        }
    }

    for ex in chapter.exercises {
        var results: [StepResult] = []
        for step in ex.steps {
            var r = StepResult(step: step)
            let clock = ContinuousClock(), began = clock.now
            do {
                try await perform(step, into: &r)
            } catch {
                r.error = error.localizedDescription
            }
            r.seconds = (clock.now - began) / .seconds(1)
            r.cwdAfter = session.cwd
            results.append(r)
        }
        var failures = results.compactMap { r -> String? in
            if case .mayFail = r.step { return nil }
            return r.error.map { "「\(r.step)」失敗：\($0)" }
        }
        failures += results.compactMap { r in
            if case .mayFail = r.step { return nil }
            if let c = r.exitCode, c != 0 { return "「\(r.step)」結束碼 \(c)：\(r.output.prefix(200))" }
            return nil
        }
        do {
            failures += try await ex.check(ExerciseContext(session: session, results: results))
        } catch {
            failures.append("檢查時發生錯誤：\(error.localizedDescription)")
        }
        let report = ExerciseReport(exercise: ex, results: results, failures: failures)
        onReport(report)
        reports.append(report)
    }
    for t in background { t.cancel(); await t.value }
    if let s = second { s.task.cancel(); _ = await s.task.value }
    _ = try? await runner.runCollecting("cd && " + chapter.teardown)
    return reports
}

/// 第二個終端機的輸出（背景 Task 寫入、主流程讀取）
final class OutputBox: @unchecked Sendable {
    private let lock = NSLock()
    private var _text = ""
    var text: String { lock.withLock { _text } }
    func append(_ s: String) { lock.withLock { _text += s } }
}

public enum ExerciseError: Error, LocalizedError {
    case setupFailed(String)
    public var errorDescription: String? {
        if case .setupFailed(let m) = self { return "無法準備練習環境：\(m.trimmingCharacters(in: .whitespacesAndNewlines))" }
        return nil
    }
}

/// 小工具：條件不成立就回傳一則失敗訊息
public func expect(_ ok: Bool, _ message: @autoclosure () -> String) -> [String] {
    ok ? [] : [message()]
}
