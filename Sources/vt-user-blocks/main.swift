// 驗收 inkling 寫的第 27 章功能：「我的帳號」（whoami、id）、「新增帳號」（useradd）拼塊，以及「登入的使用者」的 w 選項
// （App/VisualTerminal 的 Block*.swift、Pipeline.swift、WorkspaceModel.swift、WorkspaceTabs.swift 符號連結）：
// 1. 用拼塊重組第 27 章 5 題，逐字比對，並在測試伺服器上執行、套用同一套檢查
// 2. 每一種選項的指令、不能執行的設定、分類與規則
// 3. 用 App 的 WorkspaceTabs／WorkspaceModel 做完 5 題（第 2、3 題在第二個分頁開「終端機裝置」），新增帳號要先確認
import AppKit
import Foundation
import VisualTerminalCore
import VisualTerminalExercises

var failures = 0, total = 0
@MainActor func check(_ ok: Bool, _ name: String) { total += 1; print(ok ? "✅" : "❌", name); if !ok { failures += 1 } }
@MainActor func same(_ got: String?, _ want: String?, _ name: String) { check(got == want, name + (got == want ? "：\(want ?? "nil")" : "：\(got ?? "nil")（應為 \(want ?? "nil")）")) }
func b(_ k: BlockKind, _ f: (inout Block) -> Void = { _ in }) -> Block { var x = Block(kind: k); f(&x); return x }
func identity(_ t: IdentityTool, _ name: String = "") -> Block { b(.userIdentity) { $0.identityTool = t; $0.userName = name } }
func users(_ t: UsersTool) -> Block { b(.onlineUsers) { $0.usersTool = t } }
func addUser(_ name: String) -> Block { b(.addUser) { $0.userName = name } }
let device = b(.terminalDevice)

enum Op { case run([Block], mayFail: Bool = false), terminal, stop }
let chapter27Blocks: [String: [Op]] = [
    "1": [.run([identity(.whoami)]), .run([b(.text) { $0.text = "$USER"; $0.expandVariables = true }])],
    "2": [.terminal, .run([users(.who)]), .stop],
    "3": [.terminal, .run([users(.w)]), .stop],
    "4": [.run([identity(.id)])],
    "7": [.run([addUser("valentina")], mayFail: true), .run([identity(.id, "valentina")], mayFail: true)],
]

func step(from op: Op) -> ExerciseStep? {
    switch op {
    case .run(let p, let fail):
        guard let c = pipelineRunCommand(p) else { return nil }
        return fail ? .mayFail(.run(c)) : .run(c)
    case .terminal: return pipelineRunCommand([device]).map(ExerciseStep.startTerminal)
    case .stop: return .stop
    }
}
func connect() async throws -> SSHConnection {
    try await SSHConnection.connect(host: "127.0.0.1", port: 2222, username: "tester", password: "tester") { _ in true }
}

@MainActor func run() async throws {
    print("== 1. 第 27 章：拼塊組出的操作和題目逐字相同")
    var derived: [Exercise] = []
    for ex in chapter27.exercises {
        let steps = (chapter27Blocks[ex.label] ?? []).compactMap(step(from:))
        let got = steps.map(\.description), want = ex.steps.map(\.description)
        check(got == want, "第 \(ex.label) 題：\(got.joined(separator: "　"))" + (got == want ? "" : "（應為 \(want)）"))
        derived.append(Exercise(ex.label, ex.question, zh: ex.questionZh, book: ex.bookSolution, steps: steps, note: ex.note, check: ex.check))
    }

    print("\n== 2. 第 27 章：在測試伺服器上用拼塊的操作做練習")
    let conn = try await connect()
    for r in try await runChapter(Chapter(number: 27, title: chapter27.title, setup: chapter27.setup, teardown: chapter27.teardown, exercises: derived), on: conn) {
        check(r.passed, "第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
    }

    print("\n== 3. 指令")
    same(Block(kind: .userIdentity).command, "whoami", "我的帳號：預設 whoami")
    same(identity(.id).command, "id", "id：自己")
    same(identity(.id, " valentina ").command, "id valentina", "id：別的帳號（去掉前後空白）")
    same(identity(.whoami, "valentina").command, "whoami", "whoami 不看帳號名稱")
    for bad in ["Laura", "-a", "a;id", "$(id)", "a b"] { same(identity(.id, bad).command, nil, "id：不能用的名稱 \(bad)") }
    same(Block(kind: .onlineUsers).command, "who", "登入的使用者：預設 who（第 19 章不變）")
    same(users(.w).command, "w", "w")
    same(addUser("valentina").command, "/usr/sbin/useradd valentina", "新增帳號：完整路徑")
    same(addUser(" web-01 ").command, "/usr/sbin/useradd web-01", "新增帳號：去掉前後空白")
    for bad in ["", "Laura", "-o", "a;id", "$(id)", "a b", "1abc"] { same(addUser(bad).command, nil, "新增帳號：不能用的名稱 \(bad.isEmpty ? "（空白）" : bad)") }

    print("\n== 4. 分類與規則")
    let k = Array(BlockKind.allCases.prefix(65))
    check(k.count == 65 && Array(k.suffix(2)) == [.userIdentity, .addUser], "共 65 種，新的 2 種在最後")
    check(BlockKind.userIdentity.category == .source && BlockKind.userIdentity.isSource && !BlockKind.userIdentity.isWrite, "我的帳號：資料來源")
    check(BlockKind.addUser.category == .source && BlockKind.addUser.isSource && BlockKind.addUser.isWrite, "新增帳號：資料來源、要確認")
    check([BlockKind.userIdentity, .addUser].allSatisfy { !$0.isSession && !$0.isAlone && !$0.isTerminal && !$0.isNavigation }, "不是工作階段、可以接連接拼塊")
    check(BlockKind.userIdentity.title == "我的帳號" && BlockKind.addUser.title == "新增帳號（useradd）" && BlockKind.onlineUsers.title == "登入的使用者", "名稱")
    check(BlockKind.onlineUsers.summary.contains("(w)") || BlockKind.onlineUsers.summary.contains("（w）"), "登入的使用者的說明提到 w")
    check([BlockKind.userIdentity, .addUser].allSatisfy { NSImage(systemSymbolName: $0.symbol, accessibilityDescription: nil) != nil }, "圖示")
    check(IdentityTool.allCases == [.whoami, .id] && UsersTool.allCases == [.who, .w] && UsersTool.w.title.contains("w"), "選項")
    check(pipelineIsWrite([addUser("valentina")]) && !pipelineIsWrite([identity(.id)]) && !pipelineIsWrite([users(.w)]), "新增帳號要確認，其他不用")
    same(pipelineRunCommand([identity(.id), b(.translate) { $0.text = ","; $0.replacement = "\\n" }]), "id | tr , '\\n'", "我的帳號可以接過濾")
    same(pipelineRunCommand([users(.w), b(.search) { $0.text = "tester" }]), "w | grep -i -F -- tester", "w 可以接過濾（搜尋預設不分大小寫）")

    try await workspace(conn)
    let leftover = try await conn.runCollecting("id valentina").exitCode
    check(leftover != 0, "伺服器上沒有建立 valentina")
    await conn.close()
    print(failures == 0 ? "\n全部通過（\(total) 項）" : "\n失敗 \(failures)/\(total) 項")
}

@MainActor func waitFor(_ seconds: Double, _ cond: () -> Bool) async {
    for _ in 0..<Int(seconds * 20) where !cond() { try? await Task.sleep(for: .milliseconds(50)) }
}
/// 執行一行；要確認時確認。回傳新的紀錄
@MainActor func perform(_ m: WorkspaceModel, _ line: [Block]) async -> LogEntry? {
    let before = m.log.count
    m.blocks = line
    guard m.canRun else { print("   canRun 是 false：\(pipelineDisplay(line) ?? "nil")"); return nil }
    m.run()
    await waitFor(10) { !m.isPreparing }
    if m.pendingConfirmation != nil { m.confirmRun() }
    await waitFor(20) { !m.isRunning }
    guard m.log.count == before + 1, let e = m.log.last, !e.running else { print("   紀錄 \(before) → \(m.log.count)"); return nil }
    return e
}

@MainActor func workspace(_ conn: SSHConnection) async throws {
    print("\n== 5. WorkspaceTabs：用工作區做完第 27 章")
    let tabs = WorkspaceTabs(connection: conn)
    await tabs.startFirst()
    let m = tabs.selected
    guard let shell = m.shell else { check(false, "startFirst()：\(m.startError ?? "")"); return }
    for ex in chapter27.exercises {
        var results: [StepResult] = [], second: WorkspaceModel?
        for op in chapter27Blocks[ex.label]! {
            switch op {
            case .run(let p, _):
                if let r = await perform(m, p) { results.append(StepResult(step: step(from: op)!, output: r.output, exitCode: r.exitCode)) }
            case .terminal:
                let t = await tabs.addTab(); second = t
                t.blocks = [device]; t.run(); tabs.select(m.id)
                await waitFor(5) { (t.log.last?.output ?? "").contains("tester") }
                results.append(StepResult(step: step(from: op)!))
            case .stop:
                guard let t = second else { continue }
                t.stop(); results.append(StepResult(step: .stop, output: t.log.last?.output ?? "")); tabs.close(t.id)
            }
        }
        var problems = results.count == ex.steps.count ? [] : ["少了 \(ex.steps.count - results.count) 個結果"]
        if problems.isEmpty { problems = try await ex.check(ExerciseContext(session: shell, results: results)) }
        check(problems.isEmpty, "第 \(ex.label) 題" + (problems.isEmpty ? "" : "：\(problems)"))
    }

    print("\n== 6. 新增帳號的確認與加入的規則")
    m.blocks = [addUser("valentina")]; let logged = m.log.count; m.run(); await waitFor(10) { !m.isPreparing }
    check(m.pendingConfirmation == "/usr/sbin/useradd valentina" && m.log.count == logged, "新增帳號：執行前先確認")
    m.cancelConfirmation()
    check(m.log.count == logged, "取消：沒有執行")
    m.blocks = []; m.add(.userIdentity); m.add(.sort); check(m.blocks.map(\.kind) == [.userIdentity, .sort], "我的帳號後面可以接過濾")
    m.blocks = []; m.add(.addUser); m.add(.sort); check(m.blocks.map(\.kind) == [.addUser], "新增帳號後面不能接過濾")
    m.blocks = []; m.add(.onlineUsers); m.add(.userIdentity); check(m.blocks.map(\.kind) == [.userIdentity], "換資料來源")
}

try await run()
exit(failures == 0 ? 0 : 1)
