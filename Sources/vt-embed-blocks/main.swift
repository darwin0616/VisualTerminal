// 驗收 inkling 寫的第 15 章拼塊：內嵌 $( )、檢查變數（set -u）
// （App/VisualTerminal 的 Block*.swift、Pipeline.swift、WorkspaceModel.swift、WorkspaceTabs.swift 符號連結）：
// 1. 用拼塊重組 linuxfun 第 15 章 8 題，逐字比對指令，並在測試伺服器上執行、套用同一套檢查
// 2. 組裝的邊界情況、分類、加入的規則
// 3. 用 App 的 WorkspaceTabs／WorkspaceModel 做完第 15 章
import AppKit
import Foundation
import VisualTerminalCore
import VisualTerminalExercises

var failures = 0, total = 0
@MainActor func check(_ ok: Bool, _ name: String) { total += 1; print(ok ? "✅" : "❌", name); if !ok { failures += 1 } }
@MainActor func same(_ got: String?, _ want: String?, _ name: String) {
    check(got == want, "\(name)：\(got.map { "`\($0)`" } ?? "nil")" + (got == want ? "" : "（應為 \(want.map { "`\($0)`" } ?? "nil")）"))
}
func b(_ k: BlockKind, _ f: (inout Block) -> Void = { _ in }) -> Block { var x = Block(kind: k); f(&x); return x }
func text(_ t: String = "", expand: Bool = false, n: Bool = false) -> Block { b(.text) { $0.text = t; $0.expandVariables = expand; $0.noNewline = n } }
func set(_ n: String, _ v: String) -> Block { b(.variable) { $0.variableName = n; $0.variableValue = v } }
func grep(_ t: String) -> Block { b(.search) { $0.text = t; $0.ignoreCase = false } }
func cd(_ p: String) -> Block { b(.changeDirectory) { $0.target = .path; $0.path = p } }
func which(_ n: String) -> Block { b(.commandType) { $0.paths = [n]; $0.commandTypeMode = .which } }
func touch(_ p: String) -> Block { b(.touchFile) { $0.paths = [p] } }
func unbound(_ on: Bool) -> Block { b(.unboundCheck) { $0.nounsetOn = on } }
func trace(_ on: Bool) -> Block { b(.traceExpansion) { $0.traceOn = on } }
func save(_ p: String) -> Block { b(.saveToFile) { $0.path = p } }
var ls: Block { b(.listDirectory) }
var lsl: Block { b(.listDirectory) { $0.longFormat = true } }
var pwd: Block { b(.currentDirectory) }
var then: Block { b(.thenAlways) }
var and: Block { b(.thenSuccess) }
var or: Block { b(.thenFailure) }
var bg: Block { b(.background) }
var embed: Block { b(.embed) }

let chapter15Blocks: [String: [[Block]]] = [
    "1": [[b(.manual) { $0.topic = "bash" }, grep("nounset")]],
    "2": [[unbound(true)], [text("$nosuchvar", expand: true)]],
    "3": [[unbound(false)], [text("$nosuchvar", expand: true)]],
    "4": [[cd("/var"), then, ls, embed, text()]],
    "5": [[set("embvar", "emb"), then, text("$embvar", expand: true), embed, text(), then, text("$embvar", expand: true)]],
    "6": [[trace(true)], [which("passwd"), embed, text()], [trace(false)]],
    "7": [[text("First", n: true), then, text("Middle", n: true), then, text("Last")]],
    "8": [[which("passwd"), embed, lsl]],
]

func step(from blocks: [Block]) -> ExerciseStep? {
    switch pipelineAction(blocks) {
    case .cd(let t)?: return .cd(t)
    case .trace(let on)?: return .trace(on)
    case .nounset(let on)?: return .nounset(on)
    default: break
    }
    guard let c = pipelineRunCommand(blocks) else { return nil }
    let names = pipelineVariableNames(blocks)
    if !names.isEmpty { return .variables(c, names: names) }
    return pipelineIsLine(blocks) ? .line(c) : .run(c)
}
func connect() async throws -> SSHConnection {
    try await SSHConnection.connect(host: "127.0.0.1", port: 2222, username: "tester", password: "tester") { _ in true }
}
func kinds(_ m: [Block]) -> [BlockKind] { m.map(\.kind) }

@MainActor func run() async throws {
    print("== 1. 第 15 章：拼塊組出的操作和題目逐字相同")
    var derived: [Exercise] = []
    for ex in chapter15.exercises {
        let ops = chapter15Blocks[ex.label] ?? []
        var steps = ops.compactMap(step(from:))
        let got = steps.map(\.description), want = ex.steps.map(\.description)
        check(got == want && ops.compactMap(pipelineDisplay) == want, "第 \(ex.label) 題：\(got.joined(separator: "　"))" + (got == want ? "" : "（應為 \(want)）"))
        if ex.label == "2", steps.count == 2 { steps[1] = .mayFail(steps[1]) }   // 這題就是要看到錯誤
        derived.append(Exercise(ex.label, ex.question, zh: ex.questionZh, book: ex.bookSolution, steps: steps, note: ex.note, check: ex.check))
    }

    print("\n== 2. 第 15 章：在測試伺服器上用拼塊的操作做練習")
    let conn = try await connect()
    let ch = Chapter(number: 15, title: chapter15.title, setup: chapter15.setup, teardown: chapter15.teardown, exercises: derived)
    for r in try await runChapter(ch, on: conn) {
        check(r.passed, "第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
    }

    print("\n== 3. 內嵌的組裝")
    same(pipelineCommand([pwd, embed, text("now: ")]), "echo 'now: ' $(pwd)", "文字後面接內嵌的結果")
    same(pipelineCommand([pwd, embed, text("$USER", expand: true)]), "echo \"$USER\" $(pwd)", "代入變數和內嵌一起用")
    same(pipelineCommand([pwd, embed, b(.text) { $0.noNewline = true; $0.useBinEcho = true }]), "/bin/echo -n $(pwd)", "echo 的選項不變")
    same(pipelineCommand([pwd, embed, text("a\nb")]), nil, "多行文字不能接收內嵌")
    same(pipelineCommand([pwd, embed, text("a\nb", expand: true)]), "echo \"a\nb\" $(pwd)", "多行＋代入變數可以")
    same(pipelineCommand([which("passwd"), embed, b(.fileType)]), "file $(which passwd)", "檔案類型")
    same(pipelineCommand([which("ls"), embed, b(.fileType) { $0.paths = ["/etc"] }]), "file /etc $(which ls)", "原本的路徑保留")
    same(pipelineCommand([text("a.txt"), embed, b(.readFile)]), "cat $(echo a.txt)", "讀取檔案")
    same(pipelineCommand([text("a.txt"), embed, b(.readFile) { $0.readMode = .head; $0.count = 3 }, grep("x")]), "head -n 3 $(echo a.txt) | grep -F -- x", "後面可以接過濾")
    same(pipelineCommand([ls, grep("a"), embed, text(), save("o.txt")]), "echo $(ls | grep -F -- a) > o.txt", "左邊有過濾、右邊存檔")
    same(pipelineCommand([pwd, embed, ls, embed, text()]), "echo $(ls $(pwd))", "多層內嵌")
    same(pipelineCommand([text("x"), and, pwd, embed, ls, or, text("none")]), "ls $(echo x && pwd) || echo none", "內嵌包住左邊整段，之後照常連接")
    same(pipelineCommand([pwd, embed, ls, and, which("ls"), embed, text()]), "echo $(ls $(pwd) && which ls)", "第二個內嵌包住前面全部")
    same(pipelineCommand([pwd, embed, text(), bg]), "echo $(pwd) &", "可以在背景執行")
    same(pipelineRunCommand([pwd, embed, text(), bg]), "echo $(pwd)", "背景執行：實際執行的不含 &")
    same(pipelineCommand([text("a\nb"), embed, text()]), nil, "多行文字（heredoc）不能放進 $( )")
    same(pipelineCommand([pwd, embed, text(), then, text("a\nb")]), "echo $(pwd) ; cat <<'EOF'\na\nb\nEOF", "內嵌之後的段可以有多行文字")
    same(pipelineCommand([b(.childShell), embed, text()]), nil, "子 shell（bash）不能放進 $( )")
    same(pipelineCommand([pwd, then, b(.childShell), embed, text()]), nil, "左邊任何一段有子 shell 都不行")
    same(pipelineCommand([b(.terminalDevice), embed, text()]), nil, "終端機裝置不能放進 $( )")
    same(pipelineCommand([pwd, embed]), nil, "內嵌後面沒有東西")
    same(pipelineCommand([embed, ls]), nil, "內嵌前面沒有東西")
    same(pipelineCommand([pwd, embed, then, ls]), nil, "內嵌後面直接接連接拼塊")
    for k in [pwd, which("ls"), cd("/etc"), touch("a"), set("a", "1"), b(.childShell), b(.unboundCheck), b(.containerList)] {
        same(pipelineCommand([pwd, embed, k]), nil, "「\(k.kind.title)」不能接收內嵌")
    }
    same(pipelineCommand([unbound(true), then, pwd]), nil, "檢查變數不能放在一行多個指令裡")
    same(pipelineCommand([unbound(true), bg]), nil, "檢查變數不能在背景執行")
    check(text().command == nil && b(.readFile).command == nil && b(.fileType).command == nil, "沒有內嵌時，沒填仍然不能執行")
    same(ls.command(embedding: nil), "ls", "command(embedding: nil)")
    check(pipelineVariableNames([set("a", "1"), then, text("x"), embed, text(), then, set("b", "2")]) == ["b"], "內嵌裡設定的變數不列入")
    check(pipelineVariableNames([set("a", "1"), then, pwd]) == ["a"], "沒有內嵌時和原本相同")
    check(pipelineIsLine([pwd, embed, ls]) && pipelineIsWrite([touch("a"), embed, text()]) && !pipelineIsWrite([pwd, embed, text()]), "pipelineIsLine、pipelineIsWrite：內嵌裡的寫入也算")
    check(pipelineIsDestructive([b(.remove) { $0.paths = ["a"] }, embed, text()]), "內嵌裡的刪除也算")

    print("\n== 4. 分類")
    let k = Array(BlockKind.allCases.prefix(43)), new = Array(k.suffix(2))
    check(k.count == 43 && new == [.embed, .unboundCheck], "共 43 種，新的 2 種在最後（\(k.count)）")
    check(new.map(\.category) == [.control, .shell] && new.map(\.title) == ["內嵌 $( )", "檢查變數"], "分類與名稱")
    check(BlockKind.embed.isConnector && k.filter(\.isConnector) == [.thenAlways, .thenSuccess, .thenFailure, .embed], "內嵌是連接拼塊")
    check(new.allSatisfy { !$0.isSource && !$0.isWrite && !$0.isSink && !$0.isNavigation && !$0.isTerminal } && new.map(\.isSession) == [false, true], "性質")
    check(k.filter(\.acceptsEmbedded) == [.readFile, .listDirectory, .text, .fileType], "可以接收內嵌的 4 種")
    check(k.allSatisfy { !$0.title.isEmpty && !$0.summary.isEmpty && NSImage(systemSymbolName: $0.symbol, accessibilityDescription: nil) != nil }, "每種都有名稱、說明，圖示都存在")
    check(Block(kind: .unboundCheck).directoryAction == .nounset(true) && unbound(false).displayCommand == "set +u" && Block(kind: .embed).command == nil, "預設值")

    try await workspace(conn)
    await conn.close()
    print(failures == 0 ? "\n全部通過（\(total) 項）" : "\n失敗 \(failures)/\(total) 項")
}

@MainActor func perform(_ m: WorkspaceModel, _ line: [Block]) async -> (StepResult?, [String]) {
    var notes: [String] = []
    m.blocks = line
    let before = m.log.count
    guard m.canRun else { return (nil, ["canRun 是 false：\(pipelineDisplay(line) ?? "nil")"]) }
    m.run()
    if pipelineIsWrite(line) != (m.pendingConfirmation != nil) { notes.append("寫入確認錯誤") }
    m.confirmRun()
    for _ in 0..<400 where m.isRunning { try? await Task.sleep(for: .milliseconds(50)) }
    guard m.log.count == before + 1, let e = m.log.last else { return (nil, notes + ["應該新增一筆紀錄"]) }
    if e.command != pipelineDisplay(line) { notes.append("紀錄的指令 \(e.command)") }
    if e.running || e.exitCode == nil { notes.append("應該已經結束") }
    if m.cwdDisplay != m.shell?.displayCwd || m.variables != m.shell?.variables || m.nounset != m.shell?.nounset || m.trace != m.shell?.trace { notes.append("畫面和工作階段的狀態不同") }
    guard let s = step(from: line) else { return (nil, notes + ["沒有對應的操作"]) }
    return (StepResult(step: s, output: e.output, exitCode: e.exitCode, cwdAfter: m.shell?.cwd ?? ""), notes)
}

@MainActor func workspace(_ conn: SSHConnection) async throws {
    print("\n== 5. WorkspaceTabs：用工作區做完第 15 章")
    let tabs = WorkspaceTabs(connection: conn)
    await tabs.startFirst()
    let m = tabs.selected
    guard let shell = m.shell else { check(false, "startFirst()：\(m.startError ?? "")"); return }
    for ex in chapter15.exercises {
        var results: [StepResult] = [], notes: [String] = []
        for line in chapter15Blocks[ex.label]! {
            let (r, n) = await perform(m, line); notes += n
            if let r { results.append(r) }
        }
        let problems = notes + (try await ex.check(ExerciseContext(session: shell, results: results)))
        check(problems.isEmpty, "第 \(ex.label) 題" + (problems.isEmpty ? "" : "：\(problems)"))
    }

    print("\n== 6. 行為")
    var (r, n) = await perform(m, [unbound(true)])
    check(n.isEmpty && m.nounset && r?.output.contains("unbound variable") == true, "開啟檢查變數")
    (r, n) = await perform(m, [cd("/etc"), and, text("$nosuchvar", expand: true), then, text("after")])
    check(r?.exitCode != 0 && r?.output.contains("unbound variable") == true && r?.output.contains("after\n") == false, "整行遇到不存在的變數就停止（\(r?.output ?? "")）")
    (r, n) = await perform(m, [cd("/usr"), and, set("x", "1")])
    check(n.isEmpty && r?.output == "" && r?.exitCode == 0 && m.cwdDisplay == "/usr", "開啟時位置與變數照常更新")
    _ = await perform(m, [unbound(false)])
    (r, n) = await perform(m, [cd("/etc"), then, set("x", "9"), then, pwd, embed, text()])
    check(r?.output == "/etc\n" && shell.cwd == "/usr" && m.variables == [ShellVariable(name: "x", value: "1")], "內嵌裡的切換目錄與變數不影響外面（\(r?.output ?? "")、\(m.variables)）")
    (r, n) = await perform(m, [text("$HOME", expand: true), embed, ls, embed, text()])
    check(n.isEmpty && r?.exitCode == 0 && r?.output == "\n", "多層內嵌在伺服器上執行（家目錄是空的，\(r?.output.debugDescription ?? "")）")
    (r, n) = await perform(m, [touch("/tmp/vt embed"), embed, text("done")])
    check(n.isEmpty && r?.output == "done\n", "內嵌裡有寫入：先確認（\(n)）")
    _ = try await conn.runCollecting("rm -f '/tmp/vt embed'")
    let t2 = await tabs.addTab()
    _ = await perform(m, [unbound(true)])
    check(m.nounset && !t2.nounset, "每個分頁各自設定")

    print("\n== 7. 加入的規則")
    func expectKinds(_ want: [BlockKind], _ name: String) { check(kinds(m.blocks) == want, "\(name)\(kinds(m.blocks) == want ? "" : "：\(kinds(m.blocks))")") }
    m.clearBlocks(); m.add(.embed); expectKinds([], "空的時候不能加內嵌")
    m.add(.commandType); m.add(.embed); m.add(.listDirectory); expectKinds([.commandType, .embed, .listDirectory], "指令類型 → 內嵌 → 列出目錄")
    m.add(.text); expectKinds([.commandType, .embed, .text], "換成另一種可以接收的拼塊")
    for kind in [BlockKind.currentDirectory, .changeDirectory, .touchFile, .variable, .childShell, .alias, .terminalDevice, .unboundCheck, .traceExpansion, .wait] { m.add(kind) }
    expectKinds([.commandType, .embed, .text], "不能接收內嵌的拼塊加不進來")
    m.add(.search); m.add(.saveToFile); expectKinds([.commandType, .embed, .text, .search, .saveToFile], "過濾與存檔可以")
    m.add(.thenSuccess); m.add(.currentDirectory); expectKinds([.commandType, .embed, .text, .search, .saveToFile, .thenSuccess, .currentDirectory], "再接下一段：任何資料來源都可以")
    m.remove(m.blocks[0].id); expectKinds([.text, .search, .saveToFile, .thenSuccess, .currentDirectory], "移除左邊：內嵌一起拿掉")
    m.blocks = [pwd, then]; m.add(.embed); expectKinds([.currentDirectory, .embed], "換掉結尾的連接拼塊")
    m.blocks = [b(.childShell)]; m.add(.embed); expectKinds([.childShell], "子 shell（bash）後面不能內嵌")
    for kind in [BlockKind.unboundCheck, .traceExpansion] {
        m.blocks = [b(kind)]; m.add(.embed); m.add(.thenSuccess); m.add(.background); m.add(.search); expectKinds([kind], "\(kind.title)後面不能接")
        m.blocks = [pwd, and]; m.add(kind); expectKinds([.currentDirectory, .thenSuccess], "\(kind.title)不能接在後面")
        m.blocks = [pwd, bg]; m.add(kind); expectKinds([kind], "換成\(kind.title)：背景執行一起拿掉")
    }
}

try await run()
exit(failures == 0 ? 0 : 1)
