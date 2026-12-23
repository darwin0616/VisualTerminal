// 驗收 inkling 寫的第 23 章功能：「變更權限（chmod）」與「執行 script」拼塊（直接執行、bash、bash -x、source、.），
// 以及 source 之後記住 script 改變的變數（App/VisualTerminal 的 Block*.swift、Pipeline.swift、WorkspaceModel.swift、WorkspaceTabs.swift 符號連結）：
// 1. 用拼塊重組第 23 章 7 題，逐字比對，並在測試伺服器上執行、套用同一套檢查
// 2. 每一種選項的指令、不能執行的設定、分類
// 3. 用 App 的 WorkspaceModel 做完 7 題，以及 source 改變、匯出、移除變數與 cd，管線與直接執行不會記住
// 4. 第 24 章（for、while、until、if 的 script）6 題：沒有新拼塊，用「輸入文字」「存到檔案」「執行 script」完成
// 5. 第 25 章（參數、read、設定檔）4 題：「執行 script」的參數欄位（paths），執行時用鍵盤回答 read
// 6. 第 26 章（let、case、shopt nocasematch）5 題：沒有新拼塊，read 有兩次時一行一行回答
import AppKit
import Foundation
import VisualTerminalCore
import VisualTerminalExercises

var failures = 0, total = 0
@MainActor func check(_ ok: Bool, _ name: String) { total += 1; print(ok ? "✅" : "❌", name); if !ok { failures += 1 } }
@MainActor func same(_ got: String?, _ want: String?, _ name: String) { check(got == want, name + (got == want ? "：\(want ?? "nil")" : "：\(got ?? "nil")（應為 \(want ?? "nil")）")) }
func b(_ k: BlockKind, _ f: (inout Block) -> Void = { _ in }) -> Block { var x = Block(kind: k); f(&x); return x }
func text(_ t: String, expand: Bool = false) -> Block { b(.text) { $0.text = t; $0.expandVariables = expand } }
func save(_ p: String) -> Block { b(.saveToFile) { $0.path = p } }
func chmod(_ p: String..., who: ModeWho = .unspecified, op: ModeOperation = .add, r: Bool = false, w: Bool = false, x: Bool = true) -> Block {
    b(.changeMode) { $0.paths = p; $0.modeWho = who; $0.modeOperation = op; $0.modeRead = r; $0.modeWrite = w; $0.modeExecute = x }
}
func script(_ p: String, _ mode: ScriptMode = .direct) -> Block { b(.runScript) { $0.path = p; $0.scriptMode = mode } }
func unset(_ n: String) -> Block { b(.variable) { $0.variableMode = .unset; $0.variableName = n } }
func set(_ n: String, _ v: String) -> Block { b(.variable) { $0.variableName = n; $0.variableValue = v } }
func cd(_ p: String) -> Block { b(.changeDirectory) { if p == "~" { $0.target = .home } else if p == ".." { $0.target = .parent } else { $0.target = .path; $0.path = p } } }
func touch(_ p: String...) -> Block { b(.touchFile) { $0.paths = p } }
func rm(_ p: String...) -> Block { b(.remove) { $0.paths = p } }

let second = "#!/bin/bash\nvar33=300\nvar42=400\necho $var33 $var42"
let commented = "#!/bin/bash\n# script to test variables and sourcing\n# define two variables\nvar33=300\nvar42=400\n# output the value of these variables\necho $var33 $var42"
let show = text("[$var33 $var42]", expand: true)
let chapter23Blocks: [String: [[Block]]] = [
    "1": [[text("echo Antwerp"), save("first.bash")], [chmod("first.bash")], [script("first.bash")]],
    "2": [[text("#!/bin/bash\nps -p $$ -o args=\necho Antwerp"), save("first.bash")], [script("first.bash")]],
    "3": [[text("#!/bin/ksh\nps -p $$ -o args=\necho Antwerp"), save("first.bash")], [script("first.bash")]],
    "4": [[text(second), save("second.bash")], [chmod("second.bash")], [script("second.bash")], [show]],
    "5": [[script("second.bash", .source)], [show]],
    "6": [[unset("var33")], [show], [script("second.bash", .dot)], [show]],
    "7": [[text(commented), save("second.bash")], [script("second.bash")], [script("second.bash", .trace)]],
]

/// 第 24 章：script 的內容就是課本解答（第 6 題修正 echo 的位置，見題目的說明），用「輸入文字」存檔再用 bash 執行
func chapter24Blocks(_ label: String) -> [[Block]] {
    let ex = chapter24.exercises.first { $0.label == label }!
    let name = ["1": "for.bash", "2": "seq.bash", "3": "while.bash", "4": "until.bash", "5": "count.bash", "6": "count.bash"][label]!
    let write = [text(ex.bookSolution), save(name)], run = [script(name, .bash)]
    switch label {
    case "1": return [[cd("loops")], write, run]
    case "5": return [write, [touch("a.txt", "b.txt", "c.txt")], run, [rm("a.txt", "b.txt", "c.txt")], run]
    case "6": return [write, run, [touch("a.txt", "b.txt")], run, [cd("..")]]
    default: return [write, run]
    }
}

/// 第 25 章：一個操作是一行拼塊，可能要在執行時輸入回答（script 裡的 read）、可能預期失敗
struct Op25 { let blocks: [Block]; var input: String? = nil; var mayFail = false }
func read(_ p: String) -> Block { b(.readFile) { $0.paths = [p] } }
func edit(_ path: String, _ find: String, _ to: String) -> Block { b(.editFile) { $0.paths = [path]; $0.text = find; $0.replacement = to; $0.replaceAll = false } }
func scriptText(_ ex: Exercise, _ name: String) -> String {
    let d = ex.steps.map(\.description).first { $0.hasPrefix("cat <<'EOF' > \(name)\n") }!
    return String(d.dropFirst("cat <<'EOF' > \(name)\n".count).dropLast("\nEOF".count))
}
func chapter25Ops(_ label: String) -> [Op25] {
    let ex = chapter25.exercises.first { $0.label == label }!
    func write(_ name: String) -> Op25 { Op25(blocks: [text(scriptText(ex, name)), save(name)]) }
    func run(_ name: String, _ args: [String]) -> Op25 { Op25(blocks: [b(.runScript) { $0.path = name; $0.scriptMode = .bash; $0.paths = args }]) }
    func ask(_ answer: String, fail: Bool = false) -> Op25 { var o = run("check.bash", []); o.input = answer; o.mayFail = fail; return o }
    let readOnly = Op25(blocks: [chmod("a.txt", who: .all, op: .remove, w: true, x: false)])
    switch label {
    case "1": return [Op25(blocks: [cd("params")]), write("reverse.bash"), run("reverse.bash", ["one", "two", "three", "four"]), run("reverse.bash", ["one", "two", "33 42", "four"])]
    case "2": return [write("exists.bash"), Op25(blocks: [touch("a.txt")]), run("exists.bash", ["a.txt", "b.txt"])]
    case "3": return [write("check.bash"), readOnly, ask("a.txt"), ask("a.txt"), ask("/etc/passwd", fail: true), ask("nothere", fail: true)]
    default: return [write("check.conf"), write("check.bash"), readOnly, ask("a.txt"), Op25(blocks: [read("/tmp/params.log")]),
                     Op25(blocks: [edit("check.conf", "logging=yes", "logging=no")]), ask("a.txt"), Op25(blocks: [read("/tmp/params.log")]), Op25(blocks: [cd("..")])]
    }
}
/// 第 26 章：script 用 bash 執行，read 的回答用 \n 分隔（每一行送一次）
func chapter26Ops(_ label: String) -> [Op25] {
    let ex = chapter26.exercises.first { $0.label == label }!
    func write(_ name: String) -> Op25 { Op25(blocks: [text(scriptText(ex, name)), save(name)]) }
    func ask(_ name: String, _ answers: String..., fail: Bool = false) -> Op25 {
        Op25(blocks: [b(.runScript) { $0.path = name; $0.scriptMode = .bash }], input: answers.joined(separator: "\n"), mayFail: fail)
    }
    switch label {
    case "1": return [Op25(blocks: [cd("more")]), write("sum.bash"), ask("sum.bash", "5", "2")]
    case "2": return [write("sum.bash"), ask("sum.bash", "5", "2"), ask("sum.bash", "500", fail: true), ask("sum.bash", "5", "0", fail: true)]
    case "3": return [write("sum.bash"), ask("sum.bash", "2", "2"), ask("sum.bash", "5", "2")]
    case "4": return [write("animals.bash"), ask("animals.bash", "LION"), ask("animals.bash", "Dog"), ask("animals.bash", "unicorn")]
    default: return [Op25(blocks: [b(.listDirectory) { $0.paths = ["/etc/init.d"] }]),
                     Op25(blocks: [read("/etc/init.d/ssh"), b(.search) { $0.text = "case \"$1\" in"; $0.ignoreCase = false }]),
                     Op25(blocks: [cd("..")]), Op25(blocks: [b(.listDirectory) { $0.showAll = true }])]
    }
}

func step(from op: Op25) -> ExerciseStep? {
    guard let s = step(from: op.blocks) else { return nil }
    let plain: ExerciseStep
    if let input = op.input, case .run(let c) = s { plain = .runWithInput(c, input: input + "\n") } else { plain = s }
    return op.mayFail ? .mayFail(plain) : plain
}

func step(from blocks: [Block]) -> ExerciseStep? {
    if blocks.count == 1, case .cd(let t)? = blocks[0].directoryAction { return .cd(t) }
    guard let c = pipelineRunCommand(blocks) else { return nil }
    if pipelineSources(blocks) { return .source(c) }
    let names = pipelineVariableNames(blocks)
    return names.isEmpty ? .run(c) : .variables(c, names: names)
}
func connect() async throws -> SSHConnection {
    try await SSHConnection.connect(host: "127.0.0.1", port: 2222, username: "tester", password: "tester") { _ in true }
}

@MainActor func run() async throws {
    print("== 1. 第 23 章：拼塊組出的操作和題目逐字相同")
    var derived: [Exercise] = []
    for ex in chapter23.exercises {
        let steps = (chapter23Blocks[ex.label] ?? []).compactMap(step(from:))
        let got = steps.map(\.description), want = ex.steps.map(\.description)
        check(got == want, "第 \(ex.label) 題：\(got.joined(separator: "　").replacingOccurrences(of: "\n", with: "⏎"))" + (got == want ? "" : "（應為 \(want)）"))
        derived.append(Exercise(ex.label, ex.question, zh: ex.questionZh, book: ex.bookSolution, steps: steps, note: ex.note, check: ex.check))
    }
    let kinds = chapter23.exercises.map { ex in (chapter23Blocks[ex.label] ?? []).map { pipelineSources($0) } }
    check(kinds[4] == [true, false] && kinds[5] == [false, false, true, false] && !kinds[0].contains(true), "只有 source 與 . 要記住變數")

    print("\n== 2. 第 23 章：在測試伺服器上用拼塊的操作做練習")
    let conn = try await connect()
    for r in try await runChapter(Chapter(number: 23, title: chapter23.title, setup: chapter23.setup, teardown: chapter23.teardown, exercises: derived), on: conn) {
        check(r.passed, "第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
    }

    print("\n== 2b. 第 24 章：拼塊組出的操作和題目逐字相同，並在測試伺服器上執行")
    var derived24: [Exercise] = []
    for ex in chapter24.exercises {
        let steps = chapter24Blocks(ex.label).compactMap(step(from:))
        let got = steps.map(\.description), want = ex.steps.map(\.description)
        check(got == want, "第 \(ex.label) 題" + (got == want ? "" : "：\(got)（應為 \(want)）"))
        derived24.append(Exercise(ex.label, ex.question, zh: ex.questionZh, book: ex.bookSolution, steps: steps, note: ex.note, check: ex.check))
    }
    for r in try await runChapter(Chapter(number: 24, title: chapter24.title, setup: chapter24.setup, teardown: chapter24.teardown, exercises: derived24), on: conn) {
        check(r.passed, "第 24 章第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
    }

    print("\n== 2c. 第 25 章：拼塊組出的操作和題目逐字相同，並在測試伺服器上執行")
    var derived25: [Exercise] = []
    for ex in chapter25.exercises {
        let steps = chapter25Ops(ex.label).compactMap(step(from:))
        let got = steps.map(\.description), want = ex.steps.map(\.description)
        check(got == want, "第 \(ex.label) 題" + (got == want ? "" : "：\(got)（應為 \(want)）"))
        derived25.append(Exercise(ex.label, ex.question, zh: ex.questionZh, book: ex.bookSolution, steps: steps, note: ex.note, check: ex.check))
    }
    for r in try await runChapter(Chapter(number: 25, title: chapter25.title, setup: chapter25.setup, teardown: chapter25.teardown, exercises: derived25), on: conn) {
        check(r.passed, "第 25 章第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
    }

    print("\n== 2d. 第 26 章：拼塊組出的操作和題目逐字相同，並在測試伺服器上執行")
    var derived26: [Exercise] = []
    for ex in chapter26.exercises {
        let steps = chapter26Ops(ex.label).compactMap(step(from:))
        let got = steps.map(\.description), want = ex.steps.map(\.description)
        check(got == want, "第 \(ex.label) 題" + (got == want ? "" : "：\(got)（應為 \(want)）"))
        derived26.append(Exercise(ex.label, ex.question, zh: ex.questionZh, book: ex.bookSolution, steps: steps, note: ex.note, check: ex.check))
    }
    for r in try await runChapter(Chapter(number: 26, title: chapter26.title, setup: chapter26.setup, teardown: chapter26.teardown, exercises: derived26), on: conn) {
        check(r.passed, "第 26 章第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
    }

    print("\n== 3. 指令")
    same(chmod("first.bash").command, "chmod +x first.bash", "預設：加上執行")
    same(chmod("a", who: .user, op: .remove, r: true, w: true, x: false).command, "chmod u-rw a", "自己、拿掉讀寫")
    same(chmod("a", who: .all, op: .assign, x: false).command, "chmod a= a", "設成：可以都不選")
    same(chmod("a", who: .group, op: .assign, r: true).command, "chmod g=rx a", "群組設成讀與執行")
    same(chmod("a", who: .others, x: false).command, nil, "加上：至少要選一種")
    same(b(.changeMode) { $0.paths = [""] }.command, nil, "沒有檔案")
    same(chmod("*.sh", "a b").command, "chmod +x *.sh 'a b'", "萬用字元、空白")
    same(chmod("-z", op: .remove).command, "chmod -x -- -z", "- 開頭的檔名")
    same(script("first.bash").command, "./first.bash", "直接執行：加上 ./")
    same(script("~/bin/run").command, "~/bin/run", "直接執行：已經有路徑")
    same(script("dir/a b").command, "'dir/a b'", "直接執行：空白")
    same(script("first.bash", .bash).command, "bash first.bash", "用 bash")
    same(script("runme", .trace).command, "bash -x runme", "追蹤")
    same(script("second.bash", .source).command, "source second.bash", "source（課本的寫法）")
    same(script("second.bash", .dot).command, ". ./second.bash", ".（課本的寫法）")
    same(script("-z", .bash).command, "bash ./-z", "- 開頭：bash")
    same(script("-z", .source).command, "source ./-z", "- 開頭：source")
    same(script(" ").command, nil, "沒有檔名"); same(script("a\nb").command, nil, "換行")
    let withArgs = { (mode: ScriptMode, args: [String]) in b(.runScript) { $0.path = "pars"; $0.scriptMode = mode; $0.paths = args }.command }
    same(withArgs(.direct, ["one", "two", "three"]), "./pars one two three", "參數")
    same(withArgs(.bash, ["33 42", "*.txt", "~/x"]), "bash pars '33 42' *.txt ~/x", "參數：空白、萬用字元、~")
    same(withArgs(.source, ["-af", ""]), "source pars -af", "參數：- 開頭照原樣、空的略過")
    same(withArgs(.trace, [""]), "bash -x pars", "沒有參數：和以前相同")

    print("\n== 4. 分類與規則")
    let k = Array(BlockKind.allCases.prefix(63))
    check(k.count == 63 && Array(k.suffix(2)) == [.changeMode, .runScript], "共 63 種，新的 2 種在最後")
    check(BlockKind.changeMode.category == .file && BlockKind.changeMode.isSource && BlockKind.changeMode.isWrite, "變更權限：檔案、要確認")
    check(BlockKind.runScript.category == .shell && BlockKind.runScript.isSource && !BlockKind.runScript.isWrite && !BlockKind.runScript.isSession && !BlockKind.runScript.isAlone, "執行 script：Shell 設定，可以接其他拼塊")
    check(BlockKind.changeMode.title == "變更權限（chmod）" && BlockKind.runScript.title == "執行 script", "名稱")
    check([BlockKind.changeMode, .runScript].allSatisfy { NSImage(systemSymbolName: $0.symbol, accessibilityDescription: nil) != nil }, "圖示")
    check(ModeWho.allCases.map(\.letter) == ["", "u", "g", "o", "a"] && ModeOperation.allCases.map(\.symbol) == ["+", "-", "="], "誰與動作")
    check(ScriptMode.allCases.count == 5 && ScriptMode.source.title.contains("source"), "執行方式")
    check(Block(kind: .changeMode).usesWildcards && Block(kind: .runScript).usesWildcards, "變更權限的檔案、script 的參數可以用萬用字元")
    check(pipelineAcceptsInput([script("a")]) && !pipelineAcceptsInput([chmod("a")]), "執行 script 時可以輸入回答")
    check(pipelineIsWrite([chmod("a")]) && !pipelineIsDestructive([chmod("a")]) && !pipelineIsWrite([script("a")]), "變更權限要確認，執行 script 不用")
    check(pipelineSources([script("a", .source), b(.sort)]) && pipelineSources([script("a", .dot)]) && !pipelineSources([script("a", .bash)]), "pipelineSources")

    try await workspace(conn)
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
@MainActor func value(_ m: WorkspaceModel, _ n: String) -> ShellVariable? { m.variables.first { $0.name == n } }
/// 執行一行，等它可以輸入時送出回答，再結束輸入（像按 Ctrl-D），等它結束。回傳新的紀錄
@MainActor func answer(_ m: WorkspaceModel, _ line: [Block], _ text: String) async -> LogEntry? {
    let before = m.log.count
    m.blocks = line
    guard m.canRun else { print("   canRun 是 false：\(pipelineDisplay(line) ?? "nil")"); return nil }
    m.run()
    await waitFor(10) { m.acceptsInput || !m.isRunning }
    guard m.acceptsInput else { print("   沒有開放輸入"); return nil }
    for answer in text.split(separator: "\n", omittingEmptySubsequences: false) {
        m.sendInput(String(answer))
        try? await Task.sleep(for: .milliseconds(200))   // 像使用者一行一行回答
    }
    m.endInput()
    await waitFor(20) { !m.isRunning }
    guard m.log.count == before + 1, let e = m.log.last, !e.running else { return nil }
    return e
}

@MainActor func workspace(_ conn: SSHConnection) async throws {
    print("\n== 5. 用工作區做完第 23 章")
    let tabs = WorkspaceTabs(connection: conn)
    await tabs.startFirst()
    let m = tabs.selected
    guard let shell = m.shell else { check(false, "startFirst()：\(m.startError ?? "")"); return }
    check(try await conn.runCollecting("cd && { " + chapter23.setup + "; }").exitCode == 0, "練習檔不存在")
    for ex in chapter23.exercises {
        var results: [StepResult] = []
        for line in chapter23Blocks[ex.label]! {
            if let e = await perform(m, line) { results.append(StepResult(step: step(from: line)!, output: e.output, exitCode: e.exitCode)) }
        }
        var problems = results.count == ex.steps.count ? [] : ["少了 \(ex.steps.count - results.count) 個結果"]
        if problems.isEmpty { problems = try await ex.check(ExerciseContext(session: shell, results: results)) }
        check(problems.isEmpty, "第 \(ex.label) 題" + (problems.isEmpty ? "" : "：\(problems)"))
        if ex.label == "5" { check(value(m, "var33")?.value == "300" && value(m, "var42")?.value == "400", "source 之後畫面的變數有 var33、var42") }
    }

    print("\n== 5b. 用工作區做完第 24 章")
    check(try await conn.runCollecting("cd && { " + chapter24.setup + "; }").exitCode == 0, "建立 loops")
    for ex in chapter24.exercises {
        var results: [StepResult] = []
        for line in chapter24Blocks(ex.label) {
            if let e = await perform(m, line) { results.append(StepResult(step: step(from: line)!, output: e.output, exitCode: e.exitCode)) }
            else if line.count == 1, line[0].kind == .changeDirectory { results.append(StepResult(step: step(from: line)!)) }
        }
        var problems = results.count == ex.steps.count ? [] : ["結果 \(results.count) 個（應為 \(ex.steps.count)）"]
        if problems.isEmpty, ex.label == "2" {
            // 紀錄每一筆最多保留 200,000 字（App 的設計，避免畫面卡住）；17000 行約 65 萬字，所以只看開頭與截斷的說明，完整內容由第 2b 節在伺服器上檢查
            let out = results[1].output
            if !(out.hasPrefix("Counting from 1 to 17000, now at 1\n") && out.hasSuffix("…（輸出過長，已截斷）") && results[1].exitCode == 0) { problems = ["\(out.prefix(40))…\(out.suffix(20))"] }
        } else if problems.isEmpty { problems = try await ex.check(ExerciseContext(session: shell, results: results)) }
        check(problems.isEmpty, "第 24 章第 \(ex.label) 題" + (ex.label == "2" ? "（紀錄超過 20 萬字時截斷）" : "") + (problems.isEmpty ? "" : "：\(problems)"))
    }
    let cleaned = try await conn.runCollecting("cd && " + chapter24.teardown).exitCode == 0
    check(m.cwdDisplay == "~" && cleaned, "回到家目錄、清理")

    print("\n== 5c. 用工作區做完第 25 章（read 用鍵盤輸入回答）")
    check(try await conn.runCollecting("cd && { " + chapter25.setup + "; }").exitCode == 0, "建立 params")
    for ex in chapter25.exercises {
        var results: [StepResult] = []
        for op in chapter25Ops(ex.label) {
            let e = op.input == nil ? await perform(m, op.blocks) : await answer(m, op.blocks, op.input!)
            if let e { results.append(StepResult(step: step(from: op)!, output: e.output, exitCode: e.exitCode)) }
            else if op.blocks.count == 1, op.blocks[0].kind == .changeDirectory { results.append(StepResult(step: step(from: op)!)) }
        }
        var problems = results.count == ex.steps.count ? [] : ["結果 \(results.count) 個（應為 \(ex.steps.count)）"]
        if problems.isEmpty { problems = try await ex.check(ExerciseContext(session: shell, results: results)) }
        check(problems.isEmpty, "第 25 章第 \(ex.label) 題" + (problems.isEmpty ? "" : "：\(problems)"))
    }
    let cleaned25 = try await conn.runCollecting("cd && " + chapter25.teardown).exitCode == 0
    check(m.cwdDisplay == "~" && cleaned25, "回到家目錄、清理")

    print("\n== 5d. 用工作區做完第 26 章（read 的回答一行一行送出）")
    check(try await conn.runCollecting("cd && { " + chapter26.setup + "; }").exitCode == 0, "建立 more")
    for ex in chapter26.exercises {
        var results: [StepResult] = []
        for op in chapter26Ops(ex.label) {
            let e = op.input == nil ? await perform(m, op.blocks) : await answer(m, op.blocks, op.input!)
            if let e { results.append(StepResult(step: step(from: op)!, output: e.output, exitCode: e.exitCode)) }
            else if op.blocks.count == 1, op.blocks[0].kind == .changeDirectory { results.append(StepResult(step: step(from: op)!)) }
        }
        var problems = results.count == ex.steps.count ? [] : ["結果 \(results.count) 個（應為 \(ex.steps.count)）"]
        if problems.isEmpty { problems = try await ex.check(ExerciseContext(session: shell, results: results)) }
        check(problems.isEmpty, "第 26 章第 \(ex.label) 題" + (problems.isEmpty ? "" : "：\(problems)"))
    }
    let cleaned26 = try await conn.runCollecting("cd && " + chapter26.teardown).exitCode == 0
    check(m.cwdDisplay == "~" && cleaned26, "回到家目錄、清理")

    print("\n== 6. source 的各種改變")
    _ = await perform(m, [set("gone", "1")])
    let changes = "var42=changed\nexport var33\nunset gone\nnewvar='a b'\ncd /tmp"
    _ = await perform(m, [text(changes), save("changes.bash")])
    var e = await perform(m, [script("changes.bash", .source)])
    check(e?.exitCode == 0, "source changes.bash")
    check(value(m, "var42")?.value == "changed" && value(m, "var33") == ShellVariable(name: "var33", value: "300", exported: true), "改變與匯出：\(m.variables)")
    check(value(m, "gone") == nil && value(m, "newvar")?.value == "a b", "移除與新增")
    check(m.cwdDisplay == "/tmp", "cd 的位置留下來：\(m.cwdDisplay)")
    check(!m.variables.contains { $0.name.hasPrefix("__vt") || $0.name.hasPrefix("BASH") || $0.name == "_" || $0.name == "PIPESTATUS" }, "沒有記住 shell 內部的變數：\(m.variables.map(\.name))")
    e = await perform(m, [text("[$gone][$newvar][$var42]", expand: true)])
    check(e?.output == "[][a b][changed]\n", "之後的指令看得到：\(e?.output ?? "nil")")
    _ = await perform(m, [cd("~")])

    _ = await perform(m, [text("piped=1\necho in pipe"), save("pipe.bash")])
    e = await perform(m, [script("pipe.bash", .source), b(.sort)])
    check(e?.output == "in pipe\n" && value(m, "piped") == nil, "管線裡 source：在子 shell，不會記住")
    _ = await perform(m, [text("#!/bin/bash\ndirect=1"), save("direct.bash")])
    _ = await perform(m, [chmod("direct.bash")])
    _ = await perform(m, [script("direct.bash")])
    _ = await perform(m, [script("direct.bash", .bash)])
    check(value(m, "direct") == nil, "直接執行、用 bash 執行：不會記住")
    e = await perform(m, [script("pipe.bash", .source), b(.thenSuccess), text("[$piped]", expand: true)])
    check(e?.output == "in pipe\n[1]\n" && value(m, "piped")?.value == "1", "一行多個指令裡 source：記住（\(e?.output ?? "nil")）")
    e = await perform(m, [script("nothere.bash", .source)])
    check(e?.exitCode == 1 && (e?.output ?? "").contains("No such file"), "找不到 script：\(e?.output ?? "nil")")

    print("\n== 7. 確認與清理")
    m.blocks = [chmod("first.bash", op: .remove)]; m.run(); await waitFor(10) { !m.isPreparing }
    check(m.pendingConfirmation == "chmod -x first.bash", "變更權限：先確認")
    m.cancelConfirmation()
    check(try await conn.runCollecting("test -x first.bash").exitCode == 0, "取消：權限沒有改")
    check(try await conn.runCollecting(chapter23.teardown + " changes.bash pipe.bash direct.bash").exitCode == 0, "清理")

    m.blocks = []; m.add(.runScript); m.add(.search); check(m.blocks.map(\.kind) == [.runScript, .search], "執行 script 後面可以接過濾")
    m.blocks = []; m.add(.changeMode); m.add(.search); check(m.blocks.map(\.kind) == [.changeMode], "變更權限後面不能接過濾")
}

try await run()
exit(failures == 0 ? 0 : 1)
