// 驗收 inkling 寫的第 13 章拼塊（; && || & 與 sleep）、一行多個指令與背景執行
// （App/VisualTerminal 的 Block*.swift、Pipeline.swift、WorkspaceModel.swift、WorkspaceTabs.swift 符號連結）：
// 1. 用拼塊重組 linuxfun 第 13 章 10 題，逐字比對指令，並在測試伺服器上執行、套用同一套檢查
// 2. 組裝的邊界情況、分類、加入／移除／移動的規則
// 3. 用 App 的 WorkspaceTabs／WorkspaceModel 做完第 13 章，以及背景執行、停止、清除紀錄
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
func text(_ t: String) -> Block { b(.text) { $0.text = t } }
func rm(_ paths: [String], i: Bool = false) -> Block { b(.remove) { $0.paths = paths; $0.interactive = i } }
func touch(_ paths: [String]) -> Block { b(.touchFile) { $0.paths = paths } }
func cd(_ p: String) -> Block { b(.changeDirectory) { $0.target = .path; $0.path = p } }
func wait(_ s: Int) -> Block { b(.wait) { $0.seconds = s } }
var cdHome: Block { b(.changeDirectory) { $0.target = .home } }
var pwd: Block { b(.currentDirectory) }
var ls: Block { b(.listDirectory) }
var then: Block { b(.thenAlways) }
var and: Block { b(.thenSuccess) }
var or: Block { b(.thenFailure) }
var bg: Block { b(.background) }
func which(_ n: String) -> Block { b(.commandType) { $0.paths = [n]; $0.commandTypeMode = .which } }
func file(_ p: String) -> Block { b(.fileType) { $0.paths = [p] } }
func save(_ p: String) -> Block { b(.saveToFile) { $0.path = p } }

let removeLine = [rm(["file55"]), and, text("success"), or, text("failed")]
let chapter13Blocks: [String: [[Block]]] = [
    "1": [[which("passwd")]],
    "2": [[file("/usr/bin/passwd")]],
    "3": [[pwd, then, pwd]],
    "4": [[cd("/etc"), and, ls]],
    "5": [[cdHome], [cd("etc"), or, cd("/etc")]],
    "6": [[cdHome, then, touch(["test42"]), and, text("it worked"), or, text("it failed")],
          [cd("/bin"), then, touch(["test42"]), and, text("it worked"), or, text("it failed")]],
    "7": [[wait(6)]],
    "8": [[wait(200), bg], [pwd]],
    "9": [[cdHome], [touch(["file55"])], removeLine, removeLine],
    "10": [[text("\"Hello World with strange' characters \\ * [ } ~ \\\\ .\"")]],
]

func step(from blocks: [Block]) -> ExerciseStep? {
    if case .cd(let t)? = pipelineAction(blocks) { return .cd(t) }
    guard let c = pipelineRunCommand(blocks) else { return nil }
    if pipelineRunsInBackground(blocks) { return .background(c) }
    return pipelineIsLine(blocks) ? .line(c) : .run(c)
}

func connect() async throws -> SSHConnection {
    try await SSHConnection.connect(host: "127.0.0.1", port: 2222, username: "tester", password: "tester") { _ in true }
}
func kinds(_ m: [Block]) -> [BlockKind] { m.map(\.kind) }

@MainActor func run() async throws {
    print("== 1. 第 13 章：拼塊組出的操作和題目逐字相同")
    var derived: [Exercise] = []
    for ex in chapter13.exercises {
        let ops = chapter13Blocks[ex.label] ?? []
        let steps = ops.compactMap(step(from:)), got = steps.map(\.description), want = ex.steps.map(\.description)
        let displays = ops.compactMap(pipelineDisplay)
        let ok = got == want && displays == want
        check(ok, "第 \(ex.label) 題：\(got.joined(separator: "　"))" + (ok ? "" : "（應為 \(want)；顯示 \(displays)）"))
        derived.append(Exercise(ex.label, ex.question, zh: ex.questionZh, book: ex.bookSolution, steps: steps, note: ex.note, check: ex.check))
    }

    print("\n== 2. 第 13 章：在測試伺服器上用拼塊的操作做練習")
    let conn = try await connect()
    let ch = Chapter(number: 13, title: chapter13.title, setup: chapter13.setup, teardown: chapter13.teardown, exercises: derived)
    for r in try await runChapter(ch, on: conn) {
        check(r.passed, "第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
    }

    print("\n== 3. 組裝的邊界情況")
    let grep = b(.search) { $0.text = "a"; $0.ignoreCase = false }, head = b(.head) { $0.count = 1 }
    let plain = pipelineCommand([ls, head])!
    same(pipelineCommand([ls, head, then, pwd]), plain + " ; pwd", "每一段可以有自己的過濾")
    same(pipelineCommand([pwd, and, ls, head]), "pwd && " + plain, "第二段也可以有過濾")
    let saved = pipelineCommand([ls, save("a.txt")])!
    same(pipelineCommand([ls, save("a.txt"), and, text("ok")]), saved + " && echo ok", "一段存到檔案後再接下一段")
    let grepOnly = pipelineCommand([ls, grep])!
    same(pipelineCommand([ls, grep, or, text("none")]), grepOnly + " || echo none", "搜尋不到時顯示")
    same(pipelineCommand([text("a\nb"), and, pwd]), "cat <<'EOF' && pwd\na\nb\nEOF", "多行文字：內容放在整行後面")
    same(pipelineCommand([text("a\nb"), then, text("c\nd")]), "cat <<'EOF' ; cat <<'EOF'\na\nb\nEOF\nc\nd\nEOF", "兩段多行文字：內容依序接在後面")
    same(pipelineCommand([text("a\nb"), bg]), "cat <<'EOF' &\na\nb\nEOF", "多行文字在背景執行：& 在第一行")
    same(pipelineRunCommand([text("a\nb"), bg]), "cat <<'EOF'\na\nb\nEOF", "實際執行的不含 &")
    same(pipelineCommand([wait(200), bg]), "sleep 200 &", "背景執行：顯示")
    same(pipelineRunCommand([wait(200), bg]), "sleep 200", "背景執行：實際執行")
    same(pipelineCommand([wait(1), and, text("done"), bg]), "sleep 1 && echo done &", "&& 的整行可以在背景執行")
    same(pipelineCommand([wait(1), then, text("done"), bg]), nil, "有 ; 的整行不能在背景執行")
    same(pipelineCommand([wait(1), bg, and, pwd]), nil, "背景執行只能在最後")
    same(pipelineCommand([pwd, bg, and, ls, bg]), nil, "背景執行不能出現兩次")
    same(pipelineCommand([bg]), nil, "只有背景執行")
    same(pipelineCommand([and, pwd]), nil, "連接拼塊在最前面")
    same(pipelineCommand([pwd, and]), nil, "連接拼塊在最後面")
    same(pipelineCommand([pwd, and, or, pwd]), nil, "連續兩個連接拼塊")
    same(pipelineCommand([pwd, and, bg]), nil, "連接拼塊後面直接背景執行")
    same(pipelineCommand([cd(" "), and, ls]), nil, "切換目錄沒填")
    same(pipelineCommand([cd("a b"), and, ls]), "cd 'a b' && ls", "切換目錄有空白：加引號")
    same(pipelineCommand([cd("x; rm -rf ~"), and, ls]), "cd 'x; rm -rf ~' && ls", "惡意路徑：加引號，不會變成另一個指令")
    same(pipelineCommand([b(.changeDirectory) { $0.target = .previous }, and, pwd]), "cd - && pwd", "cd -")
    same(pipelineCommand([cd("/etc"), head, and, ls]), nil, "切換目錄後面不能接過濾")
    same(pipelineCommand([cd("/etc"), bg]), nil, "只有切換目錄不能在背景執行")
    same(pipelineCommand([b(.terminalDevice), and, pwd]), nil, "終端機裝置不能放在一行多個指令裡")
    same(pipelineCommand([b(.terminalDevice), bg]), nil, "終端機裝置不能在背景執行")
    same(pipelineCommand([b(.traceExpansion), then, pwd]), nil, "顯示展開不能放在一行多個指令裡")
    same(pipelineCommand([b(.directoryStack) { $0.path = "/etc" }, and, pwd]), nil, "目錄堆疊不能放在一行多個指令裡")
    same(pipelineCommand([b(.alias) { $0.aliasMode = .define; $0.aliasName = "x"; $0.aliasValue = "ls" }, and, pwd]), nil, "建立別名不能放在一行多個指令裡")
    same(pipelineCommand([b(.alias) { $0.aliasMode = .run; $0.aliasName = "city" }, and, pwd]), "city && pwd", "執行別名可以")
    same(wait(0).command, nil, "等待 0 秒：不組")
    check(Block(kind: .wait).command == "sleep 5", "等待的預設是 5 秒")
    check([BlockKind.thenAlways, .thenSuccess, .thenFailure, .background].allSatisfy { Block(kind: $0).command == nil }, "連接拼塊本身沒有指令")

    print("\n== 4. 整行的性質")
    check(pipelineIsWrite([pwd, and, touch(["a"])]) && pipelineIsWrite([ls, save("a"), and, pwd]) && pipelineIsWrite([rm(["a"]), bg]), "任何一段是寫入，整行就是寫入")
    check(!pipelineIsWrite([cd("/etc"), and, ls]) && !pipelineIsWrite([pwd, bg]) && !pipelineIsWrite([]), "沒有寫入")
    check(pipelineIsDestructive([pwd, and, rm(["a"])]) && !pipelineIsDestructive([touch(["a"])]), "pipelineIsDestructive：任何一段有刪除")
    check(pipelineAcceptsInput([pwd, and, rm(["a"])]) && !pipelineAcceptsInput([rm(["a"]), bg]) && !pipelineAcceptsInput([pwd, and, ls]), "鍵盤輸入：整行有刪除時開啟，背景不開")
    check(pipelineIsLine([pwd, and, ls]) && !pipelineIsLine([pwd]) && !pipelineIsLine([pwd, bg]) && !pipelineIsLine([]), "pipelineIsLine")
    check(pipelineRunsInBackground([pwd, bg]) && !pipelineRunsInBackground([pwd]) && !pipelineRunsInBackground([]), "pipelineRunsInBackground")
    let segs = pipelineSegments([pwd, and, ls, head, bg])
    check(segs.count == 2 && segs[0].connector == nil && kinds(segs[0].blocks) == [.currentDirectory] && segs[1].connector == .thenSuccess && kinds(segs[1].blocks) == [.listDirectory, .head], "pipelineSegments：背景執行不算在段裡")
    check(activeSegmentRange([pwd, and, ls, head, bg]) == 2..<4 && activeSegmentRange([pwd, and]) == 2..<2 && activeSegmentRange([]) == 0..<0 && activeSegmentRange([pwd]) == 0..<1, "activeSegmentRange")
    check(kinds(pipelineNormalized([and, pwd, and, or, ls, or, bg])) == [.currentDirectory, .thenSuccess, .listDirectory, .thenFailure], "pipelineNormalized")
    check(pipelineNormalized([bg]).isEmpty && kinds(pipelineNormalized([pwd, bg])) == [.currentDirectory, .background], "pipelineNormalized：背景執行")
    check(pipelineAction([cd("/etc")]) == .cd(.path("/etc")) && pipelineAction([cd("/etc"), and, ls]) == nil, "pipelineAction：只有單獨一塊")

    print("\n== 5. 分類")
    let k = Array(BlockKind.allCases.prefix(38))   // 階段 08 的 38 種；之後的階段由自己的工具檢查
    check(k.count == 38 && Array(k.suffix(5)) == [.thenAlways, .thenSuccess, .thenFailure, .background, .wait], "共 38 種，新的 5 種在最後（\(k.count)）")
    let noIcon = k.filter { NSImage(systemSymbolName: $0.symbol, accessibilityDescription: nil) == nil }.map(\.title)
    check(noIcon.isEmpty, "每種拼塊的圖示（SF Symbol）都存在\(noIcon.isEmpty ? "" : "，缺：\(noIcon)")")
    check(BlockCategory.allCases.last == .control && BlockCategory.control.title == "控制運算子" && BlockCategory.allCases.count == 8, "新分類在最後")
    check(k.filter { $0.category == .control } == Array(k.suffix(5)), "控制運算子 5 種")
    check(k.filter(\.isConnector) == [.thenAlways, .thenSuccess, .thenFailure] && k.compactMap(\.connectorSymbol) == [";", "&&", "||"], "連接拼塊與寫法")
    check(k.suffix(5).filter(\.isSource) == [.wait] && k.suffix(5).allSatisfy { !$0.isWrite && !$0.isSink && !$0.isNavigation && !$0.isTerminal && !$0.isSession }, "性質")
    check(k.suffix(5).map(\.title) == ["然後（;）", "成功才（&&）", "失敗才（||）", "背景執行（&）", "等待（sleep）"], "名稱")
    check(k.allSatisfy { !$0.title.isEmpty && !$0.symbol.isEmpty && !$0.summary.isEmpty }, "每種都有名稱、圖示、說明")

    try await workspace(conn)
    await conn.close()
    print(failures == 0 ? "\n全部通過（\(total) 項）" : "\n失敗 \(failures)/\(total) 項")
}

@MainActor func waitFor(_ seconds: Double, _ cond: () -> Bool) async {
    for _ in 0..<Int(seconds * 20) where !cond() { try? await Task.sleep(for: .milliseconds(50)) }
}

/// 在分頁 m 執行一行（和畫面上操作相同：設定拼塊 → 執行 → 寫入時確認），回傳 StepResult 與問題
@MainActor func perform(_ m: WorkspaceModel, _ line: [Block]) async -> (StepResult?, [String]) {
    var notes: [String] = []
    m.blocks = line
    let before = m.log.count, dirBefore = m.cwdDisplay, began = ContinuousClock.now
    guard m.canRun else { return (nil, ["canRun 是 false：\(pipelineDisplay(line) ?? "nil")"]) }
    m.run()
    if pipelineIsWrite(line) {
        if m.pendingConfirmation != pipelineCommand(line) || m.log.count != before { notes.append("寫入前應該先確認（\(m.pendingConfirmation ?? "nil")）") }
        if m.pendingIsDestructive != line.contains(where: { $0.kind == .remove }) { notes.append("pendingIsDestructive 錯誤") }
        m.confirmRun()
    } else if m.pendingConfirmation != nil { notes.append("不是寫入，不應該要求確認") }
    let background = pipelineRunsInBackground(line)
    if background {
        if m.isRunning || !m.canRun || !m.hasBackground || m.log.last?.background != true { notes.append("背景執行：應該馬上可以再執行") }
        try? await Task.sleep(for: .milliseconds(500))
    } else {
        await waitFor(20) { !m.isRunning }
    }
    guard m.log.count == before + 1, let e = m.log.last else { return (nil, notes + ["應該新增一筆紀錄"]) }
    if e.command != pipelineDisplay(line) { notes.append("紀錄的指令 \(e.command)") }
    if e.directory != dirBefore { notes.append("紀錄的位置 \(e.directory)，應為 \(dirBefore)") }
    if e.running != background { notes.append("running 應該是 \(background)") }
    if m.cwdDisplay != m.shell?.displayCwd { notes.append("畫面的位置 \(m.cwdDisplay) 和工作階段 \(m.shell?.displayCwd ?? "") 不同") }
    var r = StepResult(step: step(from: line)!, output: e.output, exitCode: e.exitCode, cwdAfter: m.shell?.cwd ?? "")
    r.seconds = (ContinuousClock.now - began) / .seconds(1)
    return (r, notes)
}

/// 用 App 的 WorkspaceTabs 做完第 13 章，再檢查背景執行與加入規則
@MainActor func workspace(_ conn: SSHConnection) async throws {
    func sleeping(_ s: Int) async throws -> Int {
        Int(try await conn.runCollecting("pgrep -fx 'sleep \(s)' | wc -l").stdout.trimmingCharacters(in: .whitespacesAndNewlines)) ?? -1
    }
    func gone(_ s: Int) async throws -> Bool {
        for _ in 0..<30 { if try await sleeping(s) == 0 { return true }; try await Task.sleep(for: .milliseconds(100)) }
        return false
    }
    print("\n== 6. WorkspaceTabs：用工作區做完第 13 章")
    let prep = try await conn.runCollecting("cd && { " + chapter13.setup + "; }")
    guard prep.exitCode == 0 else { check(false, "準備練習環境：\(prep.stderr)"); return }
    let tabs = WorkspaceTabs(connection: conn)
    await tabs.startFirst()
    let m = tabs.selected
    guard let shell = m.shell else { check(false, "startFirst()：\(m.startError ?? "")"); return }
    for ex in chapter13.exercises {
        var results: [StepResult] = [], notes: [String] = []
        for line in chapter13Blocks[ex.label]! {
            let (r, n) = await perform(m, line); notes += n
            if let r { results.append(r) }
        }
        let problems = notes + (try await ex.check(ExerciseContext(session: shell, results: results)))
        check(problems.isEmpty, "第 \(ex.label) 題（之後在 \(m.cwdDisplay)）" + (problems.isEmpty ? "" : "：\(problems)"))
    }

    print("\n== 7. 背景執行與停止")
    let sleeper = m.log.first { $0.background }!.id
    func entry(_ id: UUID) -> LogEntry? { m.log.first { $0.id == id } }
    check(entry(sleeper)?.running == true && m.hasBackground && !m.isRunning, "第 8 題的 sleep 200 還在背景執行，之後的題目不受影響")
    m.clearLog()
    check(m.log.map(\.id) == [sleeper], "清除紀錄：執行中的留著")
    m.stopBackground(sleeper)
    check(entry(sleeper)?.stopped == true && entry(sleeper)?.running == false && !m.hasBackground, "停止背景的指令")
    check(try await gone(200), "伺服器上的 sleep 200 也結束了")

    _ = await perform(m, [wait(1), and, text("done"), bg])
    let b1 = m.log.last!.id
    _ = await perform(m, [wait(300), bg])
    let b2 = m.log.last!.id
    let (r, n) = await perform(m, [text("front")])
    check(n.isEmpty && r?.output == "front\n", "兩個背景的指令執行中，前景照常執行（\(n)）")
    await waitFor(5) { entry(b1)?.running == false }
    check(entry(b1)?.output == "done\n" && entry(b1)?.exitCode == 0 && entry(b1)?.stopped == false, "背景的指令結束：輸出與結束碼記在自己那一筆")
    check(entry(b2)?.running == true && m.hasBackground, "另一個背景的指令不受影響")
    m.blocks = [wait(301)]; m.run()
    check(m.isRunning && !m.canRun, "前景執行中")
    try await Task.sleep(for: .milliseconds(500))
    m.stop()
    check(!m.isRunning && m.log.last?.stopped == true && entry(b2)?.running == true, "停止前景的指令：背景的繼續")
    // 剛停止就執行下一個：前一個太晚結束時不能影響它
    m.blocks = [wait(2)]; m.run()
    try await Task.sleep(for: .milliseconds(800))
    check(m.isRunning && m.log.last?.running == true, "停止後馬上執行下一個：仍在執行中")
    await waitFor(5) { !m.isRunning }
    check(m.log.last?.exitCode == 0 && m.log.last?.stopped == false, "下一個正常結束")
    check(try await gone(301), "停止的前景指令在伺服器上也結束了")

    m.blocks = [rm(["no-such-file"], i: true), bg]
    m.run(); m.confirmRun()
    check(!m.acceptsInput && m.pendingConfirmation == nil, "背景的刪除：先確認，不開輸入")
    await waitFor(5) { m.log.last?.running == false }
    check(m.log.last?.exitCode == 1 && m.log.last?.output.contains("No such file") == true, "背景指令的錯誤也記在那一筆")

    // 一行裡有 rm -i：可以回答，之後的指令依回答的結果執行；位置也會更新
    _ = await perform(m, [cdHome])
    _ = await perform(m, [touch(["file55"])])
    m.blocks = [cd("/etc"), and, rm(["/home/tester/file55"], i: true), and, text("ok")]
    m.run(); m.confirmRun()
    await waitFor(5) { m.log.last?.output.hasSuffix("? ") == true }
    check(m.acceptsInput, "一行裡的 rm -i：可以輸入")
    m.sendInput("y")
    await waitFor(5) { !m.isRunning }
    check(m.log.last?.output.hasSuffix("? y\nok\n") == true && m.cwdDisplay == "/etc", "回答 y：接著執行 echo ok，位置在 /etc（\(m.log.last?.output.debugDescription ?? "")、\(m.cwdDisplay)）")
    m.blocks = [cd("/usr"), and, wait(302)]; m.run()
    try await Task.sleep(for: .milliseconds(500)); m.stop()
    check(m.cwdDisplay == "/etc" && shell.cwd == "/etc", "中途停止：位置不變")
    check(try await gone(302), "中途停止的整行在伺服器上也結束了")

    let t2 = await tabs.addTab()
    _ = await perform(t2, [wait(303), bg])
    check(try await sleeping(303) == 1 && !tabs.anyRunning, "分頁 2 在背景執行")
    tabs.close(t2.id)
    check(try await gone(303) && entry(b2)?.running == true, "關閉分頁：那個分頁的背景指令結束，其他分頁的不受影響")
    m.stopAll()
    check(try await gone(300) && !m.hasBackground, "stopAll：全部停止")
    _ = try await conn.runCollecting("cd && { " + chapter13.teardown + "; }")

    print("\n== 8. 加入、移除、移動的規則")
    func expectKinds(_ want: [BlockKind], _ name: String) { check(kinds(m.blocks) == want, "\(name)\(kinds(m.blocks) == want ? "" : "：\(kinds(m.blocks))")") }
    m.clearBlocks(); expectKinds([], "清空拼塊")
    m.add(.thenSuccess); m.add(.background); expectKinds([], "空的時候不能加連接拼塊、背景執行")
    m.add(.changeDirectory); m.add(.thenSuccess); m.add(.listDirectory); expectKinds([.changeDirectory, .thenSuccess, .listDirectory], "切換目錄 → 成功才 → 列出目錄")
    m.add(.head); m.add(.saveToFile); m.add(.search); expectKinds([.changeDirectory, .thenSuccess, .listDirectory, .head, .search, .saveToFile], "過濾與存檔加在最後一段")
    m.add(.readFile); expectKinds([.changeDirectory, .thenSuccess, .readFile, .head, .search, .saveToFile], "新的資料來源只換最後一段的第一塊")
    m.add(.background); expectKinds([.changeDirectory, .thenSuccess, .readFile, .head, .search, .saveToFile, .background], "加上背景執行")
    m.add(.thenAlways); m.add(.background); check(m.blocks.count == 7, "背景執行後面不能再接")
    m.add(.countLines); check(m.blocks.last?.kind == .background && m.blocks.count == 8 && m.blocks[6].kind == .saveToFile, "有背景執行時，過濾仍加在它前面")
    let h = m.blocks.first { $0.kind == .head }!.id, s = m.blocks.first { $0.kind == .search }!.id
    check(!m.canMove(h, up: true) && m.canMove(h, up: false) && m.canMove(s, up: true), "過濾只能在自己那一段移動")
    m.move(s, up: true); check(kinds(m.blocks)[3...4] == [.search, .head], "上移")
    m.move(s, up: true); check(kinds(m.blocks)[2...3] == [.readFile, .search], "不能移到資料來源的位置")
    let first = m.blocks[0].id, src = m.blocks[2].id, conj = m.blocks[1].id
    check([first, src, conj, m.blocks[6].id, m.blocks[7].id].allSatisfy { !m.canMove($0, up: true) && !m.canMove($0, up: false) }, "其他拼塊不能移動")
    m.remove(first); check(m.blocks.first?.kind == .readFile, "移除第一段：連接拼塊一起拿掉")

    m.blocks = [pwd, and, ls, or, text("x")]
    m.remove(m.blocks[2].id); expectKinds([.currentDirectory, .thenSuccess, .text], "移除中間一段：留下一個連接拼塊")
    m.remove(m.blocks[2].id); expectKinds([.currentDirectory, .thenSuccess], "移除最後一段：留著連接拼塊，可以接新的")
    check(!m.canRun, "結尾是連接拼塊：不能執行")
    m.add(.thenFailure); expectKinds([.currentDirectory, .thenFailure], "換成另一種連接拼塊")
    m.add(.background); expectKinds([.currentDirectory, .thenFailure], "連接拼塊後面不能直接背景執行")
    m.add(.terminalDevice); m.add(.traceExpansion); m.add(.directoryStack); expectKinds([.currentDirectory, .thenFailure], "終端機裝置、顯示展開、目錄堆疊不能接在後面")
    m.add(.remove); expectKinds([.currentDirectory, .thenFailure, .remove], "寫入拼塊可以接在後面")
    for kind in [BlockKind.terminalDevice, .traceExpansion, .directoryStack] {
        m.blocks = [b(kind)]; m.add(.thenSuccess); m.add(.background); expectKinds([kind], "\(kind.title)後面不能接")
    }
    m.blocks = [wait(1), bg]; m.add(.terminalDevice); expectKinds([.terminalDevice], "換成終端機裝置：背景執行一起拿掉")
    m.blocks = [wait(1), bg]; m.add(.currentDirectory); expectKinds([.currentDirectory, .background], "換資料來源：背景執行留著")
}

try await run()
exit(failures == 0 ? 0 : 1)
