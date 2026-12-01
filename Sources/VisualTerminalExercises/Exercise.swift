import Foundation
import VisualTerminalCore

/// 練習題的一個操作（之後由拼塊產生；目前由題目直接指定）
public enum ExerciseStep: Sendable, CustomStringConvertible {
    case cd(DirectoryTarget)
    case pushd(String)
    case popd
    case run(String)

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
        case .run(let c): return c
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
    public let question: String        // 課本原文
    public let questionZh: String      // 中文
    public let bookSolution: String    // 課本解答
    public let steps: [ExerciseStep]
    public let note: String?           // 和課本不同的地方、拼塊要注意的事
    /// 回傳失敗原因；空陣列代表通過
    public let check: @Sendable (ExerciseContext) async throws -> [String]

    public init(_ number: Int, _ question: String, zh: String, book: String, steps: [ExerciseStep], note: String? = nil,
                check: @escaping @Sendable (ExerciseContext) async throws -> [String]) {
        self.number = number; self.question = question; self.questionZh = zh; self.bookSolution = book
        self.steps = steps; self.note = note; self.check = check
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
    for ex in chapter.exercises {
        var results: [StepResult] = []
        for step in ex.steps {
            var r = StepResult(step: step)
            do {
                switch step {
                case .cd(let t): try await session.changeDirectory(t)
                case .pushd(let p): r.stack = try await session.pushDirectory(p).map(session.display)
                case .popd: r.stack = try await session.popDirectory().map(session.display)
                case .run(let c):
                    for try await e in session.run(c) {
                        switch e {
                        case .stdout(let s), .stderr(let s): r.output += s
                        case .exit(let code): r.exitCode = code
                        }
                    }
                }
            } catch {
                r.error = error.localizedDescription
            }
            r.cwdAfter = session.cwd
            results.append(r)
        }
        var failures = results.compactMap { r in r.error.map { "「\(r.step)」失敗：\($0)" } }
        failures += results.compactMap { r in
            if case .run = r.step, let c = r.exitCode, c != 0 { return "「\(r.step)」結束碼 \(c)：\(r.output.prefix(200))" }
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
    _ = try? await runner.runCollecting("cd && " + chapter.teardown)
    return reports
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
