// 驗收 inkling 寫的第 16 章拼塊：歷史紀錄（history）、重複執行（!! !5 !e !?42）、放回拼塊
// （App/VisualTerminal 的 Block*.swift、Pipeline.swift、WorkspaceModel.swift、WorkspaceTabs.swift 符號連結）：
// 1. 用拼塊重組 linuxfun 第 16 章 9 題，逐字比對，並在測試伺服器上執行、套用同一套檢查
// 2. 操作與分類、加入的規則
// 3. 用 App 的 WorkspaceTabs／WorkspaceModel 做完第 16 章，以及重複執行時的確認、輸入、背景與保留數量
import AppKit
import Foundation
import VisualTerminalCore
import VisualTerminalExercises

var failures = 0, total = 0
@MainActor func check(_ ok: Bool, _ name: String) { total += 1; print(ok ? "✅" : "❌", name); if !ok { failures += 1 } }
func b(_ k: BlockKind, _ f: (inout Block) -> Void = { _ in }) -> Block { var x = Block(kind: k); f(&x); return x }
func text(_ t: String, expand: Bool = false) -> Block { b(.text) { $0.text = t; $0.expandVariables = expand } }
func set(_ n: String, _ v: String) -> Block { b(.variable) { $0.variableName = n; $0.variableValue = v } }
func grep(_ t: String) -> Block { b(.search) { $0.text = t; $0.ignoreCase = false } }
func cd(_ p: String) -> Block { b(.changeDirectory) { $0.target = .path; $0.path = p } }
func touch(_ p: String) -> Block { b(.touchFile) { $0.paths = [p] } }
func rm(_ p: String, i: Bool = false) -> Block { b(.remove) { $0.paths = [p]; $0.interactive = i } }
func history(_ n: Int?) -> Block { b(.historyList) { $0.historyLimited = n != nil; $0.count = n ?? 10 } }
func again(_ m: RepeatMode, _ t: String = "", n: Int = 1) -> Block { b(.historyRepeat) { $0.repeatMode = m; $0.repeatText = t; $0.repeatNumber = n } }
var pwd: Block { b(.currentDirectory) }
var and: Block { b(.thenSuccess) }
var bg: Block { b(.background) }

let long = "The answer to the meaning of life, the universe and everything is 42"
let chapter16Blocks: [String: [[Block]]] = [
    "1": [[text(long)]],
    "2": [[again(.last)], [again(.prefix, "e")]],
    "3": [[history(5)]],
    "4": [[again(.number, n: 1)]],
    "5": [[text("$HISTSIZE", expand: true)]],
    "6": [[text("$HISTFILE", expand: true)]],
    "7": [[text("$HISTFILESIZE", expand: true)]],
    "8": [[set("HISTSIZE", "5000")], [text("$HISTSIZE", expand: true)]],
    "9": [[b(.manual) { $0.topic = "bash" }, grep("history enabled exits")]],
]

func step(from blocks: [Block]) -> ExerciseStep? {
    switch pipelineAction(blocks) {
    case .history(let n)?: return .history(n)
    case .again(let e)?: return .again(e)
    case .cd(let t)?: return .cd(t)
    default: break
    }
    guard let c = pipelineRunCommand(blocks) else { return nil }
    let names = pipelineVariableNames(blocks)
    return names.isEmpty ? .run(c) : .variables(c, names: names)
}
func connect() async throws -> SSHConnection {
    try await SSHConnection.connect(host: "127.0.0.1", port: 2222, username: "tester", password: "tester") { _ in true }
}
func kinds(_ m: [Block]) -> [BlockKind] { m.map(\.kind) }

@MainActor func run() async throws {
    print("== 1. 第 16 章：拼塊組出的操作和題目逐字相同")
    var derived: [Exercise] = []
    for ex in chapter16.exercises {
        let ops = chapter16Blocks[ex.label] ?? [], steps = ops.compactMap(step(from:))
        let got = steps.map(\.description), want = ex.steps.map(\.description)
        check(got == want && ops.compactMap(pipelineDisplay) == want, "第 \(ex.label) 題：\(got.joined(separator: "　"))" + (got == want ? "" : "（應為 \(want)）"))
        derived.append(Exercise(ex.label, ex.question, zh: ex.questionZh, book: ex.bookSolution, steps: steps, note: ex.note, check: ex.check))
    }

    print("\n== 2. 第 16 章：在測試伺服器上用拼塊的操作做練習")
    let conn = try await connect()
    let ch = Chapter(number: 16, title: chapter16.title, setup: chapter16.setup, teardown: chapter16.teardown, exercises: derived)
    for r in try await runChapter(ch, on: conn) {
        check(r.passed, "第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
    }

    print("\n== 3. 操作與分類")
    check(history(nil).directoryAction == .history(nil) && history(nil).displayCommand == "history", "history：全部")
    check(history(0).directoryAction == nil && history(0).displayCommand == nil, "history 0：不組")
    check(Block(kind: .historyList).displayCommand == "history 10" && Block(kind: .historyRepeat).displayCommand == "!!", "預設值")
    check(again(.containing, " 42 ").directoryAction == .again(.containing("42")) && again(.containing, "42").displayCommand == "!?42", "包含文字：去掉前後空白")
    check([again(.prefix), again(.prefix, "  "), again(.containing), again(.containing, "a\nb"), again(.number, n: 0)].allSatisfy { $0.directoryAction == nil && $0.displayCommand == nil }, "沒填、有換行、編號 0：不能執行")
    check(again(.last, "x", n: 0).directoryAction == .again(.last), "上一個：不看其他欄位")
    let one = text("a"), two = one.copied()
    var same = one; same = two
    check(one.id != two.id && two.text == "a" && two.kind == .text && same.id == two.id, "copied()：內容相同、id 不同")
    let k = Array(BlockKind.allCases.prefix(45)), new = Array(k.suffix(2))
    check(k.count == 45 && new == [.historyList, .historyRepeat], "共 45 種，新的 2 種在最後（\(k.count)）")
    check(new.allSatisfy { $0.category == .shell && $0.isSession && !$0.isSource && !$0.isWrite && !$0.isConnector && !$0.acceptsEmbedded } && new.map(\.title) == ["歷史紀錄", "重複執行"], "分類、性質、名稱")
    check(k.filter(\.isAlone) == [.directoryStack, .terminalDevice, .traceExpansion, .unboundCheck] + new, "isAlone")
    check(k.allSatisfy { !$0.title.isEmpty && !$0.summary.isEmpty && NSImage(systemSymbolName: $0.symbol, accessibilityDescription: nil) != nil }, "每種都有名稱、說明，圖示都存在")
    check(RepeatMode.allCases.map(\.title) == ["上一個（!!）", "編號（!5）", "開頭是（!e）", "包含（!?字）"], "RepeatMode")
    for x in [history(5), again(.last)] {
        check([[x, and, pwd], [pwd, and, x], [x, bg], [x, grep("a")]].allSatisfy { pipelineCommand($0) == nil }, "\(x.kind.title)不能和其他拼塊組在一起")
    }

    try await workspace(conn)
    await conn.close()
    print(failures == 0 ? "\n全部通過（\(total) 項）" : "\n失敗 \(failures)/\(total) 項")
}

@MainActor func waitFor(_ seconds: Double, _ cond: () -> Bool) async {
    for _ in 0..<Int(seconds * 20) where !cond() { try? await Task.sleep(for: .milliseconds(50)) }
}

@MainActor func perform(_ m: WorkspaceModel, _ line: [Block]) async -> StepResult? {
    m.blocks = line
    let before = m.log.count
    guard m.canRun else { print("   canRun 是 false：\(pipelineDisplay(line) ?? "nil")"); return nil }
    m.run(); m.confirmRun()
    await waitFor(20) { !m.isRunning }
    guard m.log.count == before + 1, let e = m.log.last, !e.running else { print("   紀錄 \(before) → \(m.log.count)"); return nil }
    return StepResult(step: step(from: line) ?? .popd, output: e.output, exitCode: e.exitCode, cwdAfter: m.shell?.cwd ?? "")
}

@MainActor func workspace(_ conn: SSHConnection) async throws {
    print("\n== 4. WorkspaceTabs：用工作區做完第 16 章")
    let tabs = WorkspaceTabs(connection: conn)
    await tabs.startFirst()
    let m = tabs.selected
    guard let shell = m.shell else { check(false, "startFirst()：\(m.startError ?? "")"); return }
    for ex in chapter16.exercises {
        var results: [StepResult] = []
        for line in chapter16Blocks[ex.label]! { if let r = await perform(m, line) { results.append(r) } }
        var problems = results.count == ex.steps.count ? [] : ["少了 \(ex.steps.count - results.count) 個結果"]
        if problems.isEmpty { problems = try await ex.check(ExerciseContext(session: shell, results: results)) }
        check(problems.isEmpty, "第 \(ex.label) 題" + (problems.isEmpty ? "" : "：\(problems)"))
    }
    check(m.log.map(\.command) == m.history.entries.map(\.command), "紀錄與歷史一致：!! 記下的是展開後的指令")
    check(m.log.allSatisfy { !$0.blocks.isEmpty } && m.history.limit == 5000, "每筆都有當時的拼塊；保留數量跟著 HISTSIZE")

    print("\n== 5. 重複執行")
    _ = await perform(m, [cd("/etc"), and, pwd])
    _ = await perform(m, [cd("/tmp")])
    var r = await perform(m, [again(.containing, "/etc &&")])
    check(r?.output == "/etc\n" && m.cwdDisplay == "/etc" && kinds(m.blocks) == [.changeDirectory, .thenSuccess, .currentDirectory], "整行的指令：重新執行，位置更新，拼塊換成當時的")
    r = await perform(m, [again(.prefix, "cd /tmp")])
    check(m.cwdDisplay == "/tmp" && m.log.last?.command == "cd /tmp", "切換目錄也能重複")
    let before = m.history.entries.count
    r = await perform(m, [again(.prefix, "nosuch")])
    check(r?.exitCode == 1 && r?.output.contains("event not found") == true && m.history.entries.count == before && m.log.last?.blocks.isEmpty == true && !m.isRunning, "找不到：顯示錯誤、不列入歷史")
    m.blocks = [again(.number, n: 9999)]; m.run()
    check(m.log.last?.command == "!9999" && m.blocks.first?.kind == .historyRepeat, "找不到時拼塊不變")

    let f = "/tmp/vt-history-test"
    _ = await perform(m, [touch(f)])
    m.blocks = [again(.last)]; let count = m.log.count; m.run()
    check(m.pendingConfirmation == "touch \(f)" && m.log.count == count && !m.pendingIsDestructive, "重複寫入的指令：一樣先確認")
    m.cancelConfirmation()
    check(m.log.count == count && m.history.entries.last?.command == "touch \(f)" && !m.isRunning, "取消：不執行、不記錄")
    _ = await perform(m, [rm(f)])
    _ = await perform(m, [touch(f)])
    m.blocks = [again(.prefix, "rm")]; m.run()
    check(m.pendingIsDestructive && m.pendingConfirmation == "rm \(f)", "重複刪除的指令：出現刪除確認")
    m.confirmRun(); await waitFor(5) { !m.isRunning }
    check(try await conn.runCollecting("test -e \(f)").exitCode == 1, "確認後才刪除")
    _ = await perform(m, [touch(f)])
    m.blocks = [rm(f, i: true)]; m.run(); m.confirmRun()
    await waitFor(5) { m.log.last?.output.hasSuffix("? ") == true }
    m.sendInput("n"); await waitFor(5) { !m.isRunning }
    m.blocks = [again(.containing, "rm -i")]; m.run(); m.confirmRun()
    await waitFor(5) { m.log.last?.output.hasSuffix("? ") == true }
    check(m.acceptsInput, "重複 rm -i：可以再回答一次")
    m.sendInput("y"); await waitFor(5) { !m.isRunning }
    check(try await conn.runCollecting("test -e \(f)").exitCode == 1, "這次回答 y：刪除了")

    m.blocks = [b(.wait) { $0.seconds = 40 }, bg]; m.run()
    m.blocks = [again(.prefix, "sleep 40")]; m.run()
    check(m.log.suffix(2).allSatisfy { $0.background && $0.running && $0.command == "sleep 40 &" && !$0.blocks.isEmpty } && !m.isRunning, "背景執行也能重複")
    m.stopAll()
    _ = await perform(m, [set("x", "7")])
    _ = await perform(m, [set("x", "8")])
    _ = await perform(m, [again(.prefix, "x=7")])
    check(m.variables.contains(ShellVariable(name: "x", value: "7")), "重複設定變數：值會記住")

    print("\n== 6. 放回拼塊、保留數量、分頁")
    let entry = m.log.first { $0.command == "cd /etc && pwd" }!
    let logged = m.log.count
    m.reuse(entry.id)
    check(kinds(m.blocks) == [.changeDirectory, .thenSuccess, .currentDirectory] && m.log.count == logged && Set(m.blocks.map(\.id)).isDisjoint(with: entry.blocks.map(\.id)), "放回拼塊：不執行，id 是新的")
    m.blocks[0].path = "/changed"
    check(m.log.first { $0.id == entry.id }?.blocks[0].path == "/etc" && m.history.find(.containing("/etc &&")) != nil, "改了拼塊，紀錄裡的不受影響")
    m.reuse(UUID()); check(m.blocks[0].path == "/changed", "沒有這一筆：不變")
    m.clearLog()
    check(m.log.isEmpty && !m.history.entries.isEmpty, "清除紀錄：歷史還在（和終端機的 clear 相同）")
    _ = await perform(m, [set("HISTSIZE", "3")])
    check(m.history.limit == 3 && m.history.entries.count == 3, "HISTSIZE=3：馬上只留 3 筆")
    r = await perform(m, [history(nil)])
    check(r?.output.split(separator: "\n").count == 3 && r?.output.hasSuffix("  history\n") == true, "history：\(r?.output ?? "nil")")
    _ = await perform(m, [set("HISTSIZE", "-1")]); check(m.history.limit == Int.max, "負數：不限制")
    _ = await perform(m, [b(.variable) { $0.variableMode = .unset; $0.variableName = "HISTSIZE" }]); check(m.history.limit == 1000, "移除 HISTSIZE：回到 1000")
    let t2 = await tabs.addTab()
    check(t2.history.entries.isEmpty, "每個分頁有自己的歷史")
    r = await perform(t2, [again(.last)]); check(r?.exitCode == 1, "新的分頁沒有上一個指令")
    check(try await conn.runCollecting("test -e ~/.bash_history").exitCode == 1, "伺服器上沒有產生 ~/.bash_history")

    print("\n== 7. 加入的規則")
    func expectKinds(_ want: [BlockKind], _ name: String) { check(kinds(m.blocks) == want, "\(name)\(kinds(m.blocks) == want ? "" : "：\(kinds(m.blocks))")") }
    for kind in [BlockKind.historyList, .historyRepeat] {
        m.blocks = [pwd, bg]; m.add(kind); expectKinds([kind], "換成\(kind.title)")
        for x in [BlockKind.thenAlways, .thenSuccess, .embed, .background, .search, .saveToFile] { m.add(x) }
        expectKinds([kind], "\(kind.title)後面不能接")
        m.add(.currentDirectory); expectKinds([.currentDirectory], "換成其他拼塊")
        m.add(.thenSuccess); m.add(kind); expectKinds([.currentDirectory, .thenSuccess], "\(kind.title)不能接在後面")
    }
}

try await run()
exit(failures == 0 ? 0 : 1)
