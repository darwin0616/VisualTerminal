// 驗收 inkling 寫的第 18 章拼塊：錯誤訊息（2>、2>&1）、保護檔案（noclobber）、存到檔案的選項、cat <
// （App/VisualTerminal 的 Block*.swift、Pipeline.swift、WorkspaceModel.swift、WorkspaceTabs.swift 符號連結）：
// 1. 用拼塊重組 linuxfun 第 18 章 6 題，逐字比對，並在測試伺服器上執行、套用同一套檢查
// 2. 課本 18.2～18.7 的例子、組裝規則、分類
// 3. 用 App 的 WorkspaceTabs／WorkspaceModel 做完第 18 章（第 5 題用兩個分頁），以及實際導向的結果、確認、加入的規則
import AppKit
import Foundation
import VisualTerminalCore
import VisualTerminalExercises

var failures = 0, total = 0
@MainActor func check(_ ok: Bool, _ name: String) { total += 1; print(ok ? "✅" : "❌", name); if !ok { failures += 1 } }
@MainActor func same(_ got: String?, _ want: String?, _ name: String) { check(got == want, name + (got == want ? "：\(want ?? "nil")" : "：\(got ?? "nil")（應為 \(want ?? "nil")）")) }
func b(_ k: BlockKind, _ f: (inout Block) -> Void = { _ in }) -> Block { var x = Block(kind: k); f(&x); return x }
func ls(_ p: String...) -> Block { b(.listDirectory) { $0.paths = p } }
func read(_ p: String..., mode: ReadMode = .all) -> Block { b(.readFile) { $0.paths = p; $0.readMode = mode } }
func text(_ t: String, expand: Bool = false) -> Block { b(.text) { $0.text = t; $0.expandVariables = expand } }
func save(_ p: String, append: Bool = false, force: Bool = false, errors: Bool = false) -> Block { b(.saveToFile) { $0.path = p; $0.append = append; $0.forceOverwrite = force; $0.includeErrors = errors } }
func errTo(_ p: String, append: Bool = false) -> Block { b(.errorOutput) { $0.errorMode = .file; $0.path = p; $0.append = append } }
func guardFiles(_ on: Bool) -> Block { b(.overwriteGuard) { $0.noclobberOn = on } }
func grep(_ t: String) -> Block { b(.search) { $0.text = t; $0.ignoreCase = false } }
func touch(_ p: String) -> Block { b(.touchFile) { $0.paths = [p] } }
var discard: Block { b(.errorOutput) }
var merge: Block { b(.errorOutput) { $0.errorMode = .merge } }
var then: Block { b(.thenAlways) }
var bg: Block { b(.background) }

enum Op { case run([Block]), mayFail([Block]), start([Block]), stop }
let chapter18Blocks: [String: [Op]] = [
    "1": [.run([guardFiles(true)])],
    "2": [.run([ls("/etc"), save("etc.txt")]), .mayFail([ls("/etc"), save("etc.txt")])],
    "3": [.run([text("$-", expand: true)])],
    "4": [.run([guardFiles(false)]), .run([text("$-", expand: true)]), .run([ls("/etc"), save("etc.txt")])],
    "5": [.run([touch("tailing.txt")]), .start([read("tailing.txt", mode: .follow)]), .run([text("hello"), save("tailing.txt", append: true)]),
          .run([text("world"), save("tailing.txt", append: true)]), .stop],
    "6": [.run([text("Justine Henin\nVenus Williams\nSerena Williams\nMartina Hingis\nKim Clijsters"), save("tennis.txt")]), .run([read("tennis.txt")])],
]

func step(from op: Op) -> ExerciseStep? {
    func one(_ p: [Block]) -> ExerciseStep? {
        if case .noclobber(let on)? = pipelineAction(p) { return .noclobber(on) }
        return pipelineRunCommand(p).map(ExerciseStep.run)
    }
    switch op {
    case .run(let p): return one(p)
    case .mayFail(let p): return one(p).map(ExerciseStep.mayFail)
    case .start(let p): return pipelineRunCommand(p).map(ExerciseStep.start)
    case .stop: return .stop
    }
}
func connect() async throws -> SSHConnection {
    try await SSHConnection.connect(host: "127.0.0.1", port: 2222, username: "tester", password: "tester") { _ in true }
}
func kinds(_ m: [Block]) -> [BlockKind] { m.map(\.kind) }

@MainActor func run() async throws {
    print("== 1. 第 18 章：拼塊組出的操作和題目逐字相同")
    var derived: [Exercise] = []
    for ex in chapter18.exercises {
        let steps = (chapter18Blocks[ex.label] ?? []).compactMap(step(from:))
        let got = steps.map(\.description), want = ex.steps.map(\.description)
        check(got == want, "第 \(ex.label) 題：\(got.joined(separator: "　"))" + (got == want ? "" : "（應為 \(want)）"))
        derived.append(Exercise(ex.label, ex.question, zh: ex.questionZh, book: ex.bookSolution, steps: steps, note: ex.note, check: ex.check))
    }
    same(pipelineDisplay([guardFiles(true)]), "set -o noclobber", "顯示：開啟")
    same(pipelineDisplay([guardFiles(false)]), "set +o noclobber", "顯示：關閉")

    print("\n== 2. 第 18 章：在測試伺服器上用拼塊的操作做練習")
    let conn = try await connect()
    for r in try await runChapter(Chapter(number: 18, title: chapter18.title, setup: chapter18.setup, teardown: chapter18.teardown, exercises: derived), on: conn) {
        check(r.passed, "第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
    }

    print("\n== 3. 組裝（包括課本 18.2～18.7 的例子）")
    same(pipelineCommand([text("x"), save("w.txt", force: true)]), "echo x >| w.txt", "強制覆蓋")
    same(pipelineCommand([text("x"), save("w.txt", append: true, force: true)]), "echo x >> w.txt", "附加時不看強制覆蓋")
    same(pipelineCommand([ls(), save("dirlist", errors: true)]), "ls > dirlist 2>&1", "一起存檔")
    same(pipelineCommand([ls(), save("a b", append: true, errors: true)]), "ls >> 'a b' 2>&1", "一起附加")
    same(pipelineCommand([ls(), merge, save("dirlist")]), "ls 2>&1 > dirlist", "課本：順序不同，只有輸出存檔")
    same(pipelineCommand([read("winter.txt"), errTo("errors.txt"), save("snow.txt")]), "cat winter.txt 2> errors.txt > snow.txt", "輸出與錯誤分開存")
    same(pipelineCommand([ls("/root"), discard]), "ls /root 2> /dev/null", "丟掉")
    same(pipelineCommand([ls("a"), errTo("~/e 1", append: true)]), "ls a 2>> ~/'e 1'", "附加錯誤訊息")
    same(pipelineCommand([ls("a"), merge, grep("a"), discard, b(.sort)]), "ls a 2>&1 | grep -F -- a 2> /dev/null | sort", "每個指令各自一個")
    same(pipelineCommand([read("text.txt", mode: .redirect)]), "cat < text.txt", "從檔案輸入")
    same(pipelineCommand([read("a*", mode: .redirect), b(.countLines)]), "cat < 'a*' | wc -l", "從檔案輸入：不展開萬用字元")
    check(!read("a*", mode: .redirect).hasWildcardPath && read("a*").hasWildcardPath, "從檔案輸入：不顯示展開的開關")
    same(pipelineCommand([read("a", "b", mode: .redirect)]), nil, "從檔案輸入：只能一個檔案")
    same(pipelineCommand([b(.currentDirectory), b(.embed), read("a", mode: .redirect)]), nil, "從檔案輸入：不能接內嵌")
    same(pipelineRunCommand([text("a\nb"), errTo("e"), save("f")]), "cat <<'EOF' 2> e > f\na\nb\nEOF", "多行文字")
    same(pipelineCommand([touch("x"), errTo("e")]), "touch x 2> e", "寫入的指令也可以接")
    same(pipelineCommand([ls("a"), merge, bg]), "ls a 2>&1 &", "背景執行")
    same(pipelineCommand([ls("a"), discard, then, ls("b"), merge]), "ls a 2> /dev/null ; ls b 2>&1", "一行多個指令")
    same(pipelineCommand([b(.currentDirectory), discard, b(.embed), ls(), merge]), "ls $(pwd 2> /dev/null) 2>&1", "內嵌")
    same(pipelineCommand([ls("a"), b(.thenFailure), text("no"), save("f", errors: true)]), "ls a || echo no > f 2>&1", "失敗才")
    let bad: [(String, [Block])] = [("最前面", [discard, ls()]), ("單獨", [merge]), ("連續兩個", [ls(), merge, discard]), ("存檔後面", [ls(), save("a"), merge]),
        ("刪除", [b(.remove) { $0.paths = ["a"] }, discard]), ("說明文件", [b(.manual) { $0.topic = "ls" }, discard]), ("沒填檔名", [ls(), errTo(" ")]),
        ("連接拼塊後面", [ls(), then, discard]), ("變數", [b(.variable) { $0.variableName = "x" }, discard]), ("切換目錄", [b(.changeDirectory) { $0.target = .home }, discard, then, ls()]),
        ("終端機裝置", [b(.terminalDevice), discard]), ("保護檔案接其他", [guardFiles(true), then, ls()])]
    for (name, p) in bad { same(pipelineCommand(p), nil, "不能執行：\(name)") }
    check(pipelineIsWrite([ls(), errTo("e")]) && pipelineIsWrite([ls(), then, ls(), errTo("e"), b(.sort)]) && !pipelineIsWrite([ls(), discard]) && !pipelineIsWrite([ls(), merge, b(.sort)]), "pipelineIsWrite：只有存到檔案算寫入")
    check(kinds(pipelineNormalized([discard, ls(), merge, then, merge, ls()])) == [.listDirectory, .errorOutput, .thenAlways, .listDirectory], "pipelineNormalized")

    let k = Array(BlockKind.allCases.prefix(47)), new = Array(k.suffix(2))
    check(k.count == 47 && new == [.errorOutput, .overwriteGuard], "共 47 種，新的 2 種在最後")
    check(new.map(\.category) == [.output, .shell] && new.map(\.title) == ["錯誤訊息", "保護檔案"] && new.allSatisfy { !$0.isSource && !$0.isWrite && !$0.isSink && !$0.isConnector && !$0.acceptsErrorOutput }, "分類、性質、名稱")
    check(BlockKind.overwriteGuard.isAlone && BlockKind.overwriteGuard.isSession && !BlockKind.errorOutput.isAlone && !BlockKind.errorOutput.isSession, "保護檔案只能單獨使用")
    check(k.allSatisfy { !$0.summary.isEmpty && NSImage(systemSymbolName: $0.symbol, accessibilityDescription: nil) != nil }, "每種都有說明，圖示都存在")
    check(ErrorMode.allCases.map(\.title) == ["丟掉（2> /dev/null）", "存到檔案（2>）", "併入輸出（2>&1）"] && ReadMode.allCases.prefix(8).last == .redirect, "選項")

    try await workspace(conn)
    await conn.close()
    print(failures == 0 ? "\n全部通過（\(total) 項）" : "\n失敗 \(failures)/\(total) 項")
}

@MainActor func waitFor(_ seconds: Double, _ cond: () -> Bool) async {
    for _ in 0..<Int(seconds * 20) where !cond() { try? await Task.sleep(for: .milliseconds(50)) }
}

@MainActor func perform(_ m: WorkspaceModel, _ line: [Block]) async -> (output: String, code: Int32?)? {
    m.blocks = line
    let before = m.log.count
    guard m.canRun else { print("   canRun 是 false：\(pipelineDisplay(line) ?? "nil")"); return nil }
    m.run()
    await waitFor(5) { !m.isPreparing }
    if pipelineIsWrite(line) != (m.pendingConfirmation != nil) { print("   確認不對：\(m.pendingConfirmation ?? "nil")"); return nil }
    m.confirmRun()
    await waitFor(20) { !m.isRunning }
    guard m.log.count == before + 1, let e = m.log.last, !e.running, e.command == pipelineDisplay(line) else { print("   紀錄 \(before) → \(m.log.count)"); return nil }
    return (e.output, e.exitCode)
}

@MainActor func workspace(_ conn: SSHConnection) async throws {
    print("\n== 4. WorkspaceTabs：用工作區做完第 18 章")
    let tabs = WorkspaceTabs(connection: conn)
    await tabs.startFirst()
    let m = tabs.selected
    guard let shell = m.shell else { check(false, "startFirst()：\(m.startError ?? "")"); return }
    check(try await conn.runCollecting(chapter18.setup).exitCode == 0, "開始前沒有練習檔")
    for ex in chapter18.exercises {
        var results: [StepResult] = [], second: WorkspaceModel?
        for op in chapter18Blocks[ex.label]! {
            switch op {
            case .run(let p), .mayFail(let p):
                if let r = await perform(m, p) { results.append(StepResult(step: step(from: op)!, output: r.output, exitCode: r.code)) }
            case .start(let p):
                let t = await tabs.addTab(); second = t
                t.blocks = p; t.run(); tabs.select(m.id)
                try await Task.sleep(for: .seconds(1))
                results.append(StepResult(step: step(from: op)!))
            case .stop:
                guard let t = second else { continue }
                await waitFor(5) { (t.log.last?.output ?? "").contains("world") }
                t.stop(); results.append(StepResult(step: .stop, output: t.log.last?.output ?? "")); tabs.close(t.id)
            }
        }
        var problems = results.count == ex.steps.count ? [] : ["少了 \(ex.steps.count - results.count) 個結果"]
        if problems.isEmpty { problems = try await ex.check(ExerciseContext(session: shell, results: results)) }
        check(problems.isEmpty, "第 \(ex.label) 題" + (problems.isEmpty ? "" : "：\(problems)"))
    }

    print("\n== 5. 實際導向的結果（在 ~/vt-redirect）")
    func file(_ name: String) async throws -> String { try await conn.runCollecting("cat ~/vt-redirect/" + name).stdout }
    _ = await perform(m, [b(.makeDirectory) { $0.path = "vt-redirect" }])
    _ = await perform(m, [b(.changeDirectory) { $0.path = "vt-redirect" }])
    _ = await perform(m, [text("in"), save("ok")])
    let missing = "ls: cannot access 'no': No such file or directory\n"
    var r = await perform(m, [ls("ok", "no"), discard])
    check(r?.output == "ok\n" && r?.code == 2, "丟掉錯誤訊息：結束碼仍然是 2")
    r = await perform(m, [ls("ok", "no"), errTo("err"), save("out")])
    let err = try await file("err"), out = try await file("out")
    check(r?.output == "" && err == missing && out == "ok\n", "輸出與錯誤分開存")
    r = await perform(m, [ls("ok", "no"), save("both", errors: true)])
    let both = try await file("both")
    check(r?.output == "" && both == missing + "ok\n", "一起存到檔案")
    r = await perform(m, [ls("ok", "no"), merge, save("only")])
    let only = try await file("only")
    check(r?.output == missing && only == "ok\n", "2>&1 > 檔案：錯誤訊息仍在畫面上")
    r = await perform(m, [ls("ok", "no"), merge, grep("cannot")])
    check(r?.output == missing && r?.code == 0, "併入輸出：後面的過濾看得到")
    r = await perform(m, [ls("ok", "no"), grep("cannot")])
    check(r?.code == 1 && r?.output == missing, "沒有併入：過濾看不到，錯誤直接顯示")
    _ = await perform(m, [ls("no"), errTo("err", append: true)])
    let twice = try await file("err"); check(twice == missing + missing, "附加錯誤訊息")
    r = await perform(m, [read("ok", mode: .redirect)]); check(r?.output == "in\n", "cat < ok")

    _ = await perform(m, [guardFiles(true)])
    check(m.noclobber && m.log.last?.output.contains("不會覆蓋") == true, "保護檔案：model.noclobber")
    r = await perform(m, [text("new"), save("ok")])
    let kept = try await file("ok"); check(r?.code == 1 && kept == "in\n", "受保護：沒有覆蓋")
    r = await perform(m, [ls("no"), errTo("err")])
    check(r?.code == 1 && r?.output.contains("cannot overwrite") == true, "受保護：2> 也不會覆蓋")
    r = await perform(m, [text("new"), save("ok", force: true)])
    let forced = try await file("ok"); check(r?.code == 0 && forced == "new\n", "強制覆蓋")
    r = await perform(m, [text("more"), save("ok", append: true)])
    let more = try await file("ok"); check(r?.code == 0 && more == "new\nmore\n", "附加不受影響")
    let t2 = await tabs.addTab(); check(!t2.noclobber, "每個分頁各自設定"); tabs.close(t2.id); tabs.select(m.id)
    _ = await perform(m, [guardFiles(false)])
    r = await perform(m, [text("x"), save("ok")]); check(!m.noclobber && r?.code == 0, "關閉後可以覆蓋")
    let clean = try await conn.runCollecting("cd && rm -r vt-redirect && " + chapter18.teardown); check(clean.exitCode == 0, "清理")

    print("\n== 6. 加入的規則")
    func expectKinds(_ want: [BlockKind], _ name: String) { check(kinds(m.blocks) == want, "\(name)\(kinds(m.blocks) == want ? "" : "：\(kinds(m.blocks))")") }
    m.blocks = []; m.add(.errorOutput); expectKinds([], "空的：不能加")
    m.add(.listDirectory); m.add(.errorOutput); expectKinds([.listDirectory, .errorOutput], "接在資料來源後面")
    m.blocks[1].errorMode = .merge; m.add(.errorOutput)
    check(kinds(m.blocks) == [.listDirectory, .errorOutput] && m.blocks[1].errorMode == .discard, "已經有一塊：換掉")
    m.add(.search); m.add(.saveToFile); expectKinds([.listDirectory, .errorOutput, .search, .saveToFile], "後面可以再加過濾與存檔")
    m.add(.errorOutput); expectKinds([.listDirectory, .errorOutput, .search, .errorOutput, .saveToFile], "放在存到檔案的前面")
    m.remove(m.blocks[2].id); expectKinds([.listDirectory, .errorOutput, .saveToFile], "刪除搜尋：它的錯誤訊息一起拿掉")
    m.add(.readFile); expectKinds([.readFile, .errorOutput, .saveToFile], "換資料來源：保留")
    m.add(.manual); expectKinds([.manual, .saveToFile], "換成說明文件：錯誤訊息一起拿掉")
    m.blocks = [ls(), bg]; m.add(.errorOutput); expectKinds([.listDirectory, .errorOutput, .background], "放在背景執行的前面")
    m.blocks = [ls(), then]; m.add(.errorOutput); expectKinds([.listDirectory, .thenAlways], "連接拼塊後面：不能加")
    m.add(.currentDirectory); m.add(.errorOutput); expectKinds([.listDirectory, .thenAlways, .currentDirectory, .errorOutput], "只看目前這一段")
    for kind in [BlockKind.remove, .manual, .variable, .terminalDevice, .changeDirectory, .childShell] {
        m.blocks = [b(kind)]; m.add(.errorOutput); expectKinds([kind], "\(kind.title)後面不能接")
    }
    m.blocks = [ls(), merge]; m.add(.overwriteGuard); expectKinds([.overwriteGuard], "保護檔案：換掉全部")
    m.add(.thenAlways); m.add(.errorOutput); m.add(.background); m.add(.saveToFile); expectKinds([.overwriteGuard], "保護檔案後面不能接")
}

try await run()
exit(failures == 0 ? 0 : 1)
