// 驗收 inkling 寫的第 12 章拼塊（拆解參數、指令類型、別名、顯示展開、輸入文字與刪除的新選項）與工作區的鍵盤輸入
// （App/VisualTerminal 的 Block*.swift、Pipeline.swift、WorkspaceModel.swift、WorkspaceTabs.swift 符號連結）：
// 1. 用拼塊重組 linuxfun 第 12 章 18 題，逐字比對指令，並在測試伺服器上執行、套用同一套檢查
// 2. 邊界情況、管線規則、分類
// 3. 用 App 的 WorkspaceTabs／WorkspaceModel 做完第 12 章（rm -i 的詢問用 sendInput 回答）
import Foundation
import VisualTerminalCore
import VisualTerminalExercises

var failures = 0, total = 0
@MainActor func check(_ ok: Bool, _ name: String) { total += 1; print(ok ? "✅" : "❌", name); if !ok { failures += 1 } }
@MainActor func same(_ got: String?, _ want: String?, _ name: String) {
    check(got == want, "\(name)：\(got.map { "`\($0)`" } ?? "nil")" + (got == want ? "" : "（應為 \(want.map { "`\($0)`" } ?? "nil")）"))
}
func b(_ k: BlockKind, _ f: (inout Block) -> Void = { _ in }) -> Block { var x = Block(kind: k); f(&x); return x }
func args(_ raw: String) -> Block { b(.splitArguments) { $0.text = raw } }
func ctype(_ names: [String], _ mode: CommandTypeMode = .type) -> Block { b(.commandType) { $0.paths = names; $0.commandTypeMode = mode } }
func alias(_ mode: AliasMode, _ name: String = "", _ value: String = "") -> Block {
    b(.alias) { $0.aliasMode = mode; $0.aliasName = name; $0.aliasValue = value }
}
func trace(_ on: Bool) -> Block { b(.traceExpansion) { $0.traceOn = on } }
func text(_ t: String, n: Bool = false, e: Bool = false, bin: Bool = false) -> Block {
    b(.text) { $0.text = t; $0.noNewline = n; $0.interpretEscapes = e; $0.useBinEcho = bin }
}
func rm(_ paths: [String], i: Bool = false, r: Bool = false, f: Bool = false) -> Block {
    b(.remove) { $0.paths = paths; $0.interactive = i; $0.recursive = r; $0.force = f }
}
func touch(_ paths: [String]) -> Block { b(.touchFile) { $0.paths = paths } }
func manual(_ topic: String) -> Block { b(.manual) { $0.topic = topic } }

/// 一個操作：執行一條管線（可能預期失敗），或執行後在輸入欄回答一行
enum Op { case run([Block]), mayFail([Block]), answer([Block], String) }

let chapter12Blocks: [String: [Op]] = [
    "1": [.run([args("'/etc/cron/cron.allow' 'file 42.txt' \"file 33.txt\"")])],
    "2": [.run([ctype(["tac"])])],
    "3": [.mayFail([alias(.query, "rm")])],
    "4": [.run([manual("rm")]), .run([touch(["testfile"])]), .answer([rm(["testfile"], i: true)], "y")],
    "5": [.run([alias(.define, "rm", "rm -i")]), .run([touch(["testfile"])]), .answer([rm(["testfile"])], "y")],
    "6": [.run([alias(.list)])],
    "7a": [.run([alias(.define, "city", "echo Antwerp")])],
    "7b": [.run([alias(.run, "city")])],
    "8": [.run([trace(true)])],
    "9": [.run([alias(.run, "city")]), .run([touch(["testfile"])]), .answer([rm(["testfile"])], "y")],
    "10": [.run([trace(false)]), .run([alias(.run, "city")])],
    "11": [.run([alias(.remove, "city")]), .mayFail([alias(.run, "city")])],
    "12": [.run([ctype(["cat", "passwd"], .which)])],
    "13": [.run([ctype(["echo"], .all)]), .run([text("Hello", bin: true)])],
    "14": [.run([text("Hello")]), .run([text("Hello", n: true)])],
    "15": [.run([text("A B  C")])],
    "16": [.run([text("4+4\\t=8\\n10+14\\t=24", e: true)])],
    "17": [.run([text("??\\\\")]), .run([args("'??\\\\' \"??\\\\\\\\\" ??\\\\\\\\")])],
    "18": [.run([text("one\\ntwo\\nthree", e: true)])],
]

func step(from blocks: [Block]) -> ExerciseStep? {
    if let a = pipelineAction(blocks) {
        switch a {
        case .cd(let t): return .cd(t)
        case .pushd(let p): return .pushd(p)
        case .popd: return .popd
        case .alias(let n, let v): return .alias(n, v)
        case .unalias(let n): return .unalias(n)
        case .trace(let on): return .trace(on)
        case .nounset(let on): return .nounset(on)
        default: return nil   // 階段 11 之後新增的操作，由各自的工具檢查
        }
    }
    return pipelineCommand(blocks).map(ExerciseStep.run)
}

func step(from op: Op) -> ExerciseStep? {
    switch op {
    case .run(let p): return step(from: p)
    case .mayFail(let p): return step(from: p).map(ExerciseStep.mayFail)
    case .answer(let p, let a): return pipelineCommand(p).map { .runWithInput($0, input: a + "\n") }
    }
}

func display(_ op: Op) -> String {
    switch op {
    case .run(let p), .mayFail(let p): return pipelineDisplay(p) ?? "nil"
    case .answer(let p, let a): return (pipelineDisplay(p) ?? "nil") + "［輸入 \(a)⏎］"
    }
}

@MainActor func verbatim(_ chapter: Chapter, _ map: [String: [Op]]) -> [Exercise] {
    var derived: [Exercise] = []
    for ex in chapter.exercises {
        guard let ops = map[ex.label] else { check(false, "第 \(ex.label) 題沒有拼塊對應"); continue }
        let steps = ops.compactMap(step(from:))
        let got = steps.map(\.description), want = ex.steps.map(\.description)
        let displays = ops.map(display)
        let ok = steps.count == ops.count && got == want && displays == want
        check(ok, "第 \(ex.label) 題：\(got.joined(separator: " ; "))" + (ok ? "" : "（應為 \(want.joined(separator: " ; "))；顯示 \(displays)）"))
        derived.append(Exercise(ex.label, ex.question, zh: ex.questionZh, book: ex.bookSolution, steps: steps, note: ex.note, check: ex.check))
    }
    return derived
}

func connect() async throws -> SSHConnection {
    try await SSHConnection.connect(host: "127.0.0.1", port: 2222, username: "tester", password: "tester") { _ in true }
}

@MainActor func run() async throws {
    print("== 1. 第 12 章：拼塊組出的操作和題目逐字相同")
    let derived = verbatim(chapter12, chapter12Blocks)
    print("\n== 2. 第 12 章：在測試伺服器上用拼塊的操作做練習")
    let conn = try await connect()
    let ch = Chapter(number: 12, title: chapter12.title, setup: chapter12.setup, teardown: chapter12.teardown, exercises: derived)
    for r in try await runChapter(ch, on: conn) {
        check(r.passed, "第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
    }
    await conn.close()

    print("\n== 3. 指令組裝的邊界情況")
    same(text("Hello").command, "echo Hello", "輸入文字：預設")
    same(text("Hello", n: true).command, "echo -n Hello", "輸入文字：不換行")
    same(text("4+4\\t=8", e: true).command, "echo -e '4+4\\t=8'", "輸入文字：-e")
    same(text("Hello", bin: true).command, "/bin/echo Hello", "輸入文字：/bin/echo")
    same(text("Hello", n: true, e: true, bin: true).command, "/bin/echo -n -e Hello", "輸入文字：全部勾選")
    same(text("a\nb", n: true, e: true, bin: true).command, "cat <<'EOF'", "輸入文字：多行不受選項影響（仍是 cat）")
    same(rm(["testfile"], i: true).command, "rm -i testfile", "刪除：-i")
    same(rm(["d"], i: true, r: true).command, "rm -ri d", "刪除：-ri")
    same(rm(["x"], i: true, f: true).command, "rm -i x", "刪除：-i 和 -f 都勾時不加 -f")
    same(rm(["x"], r: true, f: true).command, "rm -rf x", "刪除：原本的 -rf 不變")
    same(rm(["x"]).command, "rm x", "刪除：原本的預設不變")
    same(args("a 'b c'  d\\ e").command, "printf '[%s]\\n' a 'b c'  d\\ e", "拆解參數：原樣送出")
    same(args("  a  ").command, "printf '[%s]\\n' a", "拆解參數：去頭尾空白")
    same(args(" ").command, nil, "拆解參數：沒填")
    for bad in ["a `id`", "$(id)", "a; rm x", "a | b", "a & b", "a && b", "a > f", "a < f", "a\nb"] {
        same(args(bad).command, nil, "拆解參數不能執行其他指令：\(bad.debugDescription)")
    }
    same(args("$HOME '$(x)'").command, nil, "拆解參數：引號裡的 $( 也不行（簡單規則）")
    same(args("$HOME *.txt").command, "printf '[%s]\\n' $HOME *.txt", "拆解參數：變數與萬用字元可以（看 shell 展開）")
    same(ctype(["tac"]).command, "type tac", "指令類型：type")
    same(ctype(["echo"], .all).command, "type -a echo", "指令類型：type -a")
    same(ctype(["cat", "passwd"], .which).command, "which cat passwd", "指令類型：which 兩個")
    same(ctype(["a b", " ls "]).command, "type 'a b' ls", "指令類型：加引號、去頭尾空白")
    same(ctype(["-x"]).command, nil, "指令類型：- 開頭不組")
    same(ctype(["", " "]).command, nil, "指令類型：沒填")
    same(alias(.list).command, "alias", "別名：列出")
    same(alias(.query, "rm").command, "alias rm", "別名：查詢")
    same(alias(.query, "a b").command, nil, "別名：查詢不合法的名稱")
    same(alias(.run, " city ").command, "city", "別名：執行（去頭尾空白）")
    same(alias(.run, "-x").command, nil, "別名：執行不合法的名稱")
    same(alias(.define, "city", "echo Antwerp").command, nil, "別名：建立沒有 shell 指令（由工作階段處理）")
    same(alias(.define, "city", "echo Antwerp").displayCommand, "alias city='echo Antwerp'", "別名：建立的顯示")
    same(alias(.define, "rm", "rm -i").displayCommand, "alias rm='rm -i'", "別名：rm='rm -i'")
    same(alias(.define, "x", "echo 'hi'").displayCommand, "alias x='echo '\\''hi'\\'''", "別名：內容有單引號")
    check(alias(.define, "city", " echo  A ").directoryAction == .alias("city", " echo  A "), "別名：內容照原樣（不去空白）")
    check(alias(.define, "city", " ").directoryAction == nil && alias(.define, "city", "a\nb").directoryAction == nil, "別名：內容空白或換行 → 不能建立")
    check(alias(.define, "a=b", "x").directoryAction == nil && alias(.define, "", "x").directoryAction == nil, "別名：名稱不合法 → 不能建立")
    same(alias(.remove, "city").displayCommand, "unalias city", "別名：移除的顯示")
    check(alias(.remove, "city").directoryAction == .unalias("city") && alias(.remove, "").directoryAction == nil, "別名：移除")
    check(alias(.list).directoryAction == nil && alias(.run, "city").directoryAction == nil, "別名：列出、執行不是工作階段操作")
    same(trace(true).displayCommand, "set -x", "顯示展開：開")
    same(trace(false).displayCommand, "set +x", "顯示展開：關")
    check(trace(true).directoryAction == .trace(true) && trace(false).directoryAction == .trace(false) && trace(true).command == nil, "顯示展開：工作階段操作")
    check(Block(kind: .traceExpansion).traceOn && Block(kind: .alias).aliasMode == .list && Block(kind: .commandType).commandTypeMode == .type
          && !Block(kind: .remove).interactive && !Block(kind: .text).noNewline, "預設：開啟、列出、type、不詢問、換行")

    print("\n== 4. 管線規則")
    same(pipelineCommand([ctype(["ls"]), b(.head) { $0.count = 1 }]), "type ls | head -n 1", "指令類型可以接過濾")
    same(pipelineCommand([args("a b"), b(.countLines)]), "printf '[%s]\\n' a b | wc -l", "拆解參數可以接計算行數")
    same(pipelineCommand([alias(.list), b(.head)]), nil, "別名不能接過濾")
    same(pipelineCommand([alias(.list), b(.saveToFile) { $0.path = "a" }]), nil, "別名不能存到檔案")
    same(pipelineDisplay([trace(true), b(.head)]), nil, "顯示展開不能接過濾")
    check(pipelineAction([alias(.define, "c", "ls")]) == .alias("c", "ls") && pipelineAction([trace(false)]) == .trace(false), "pipelineAction：別名、顯示展開")
    check(pipelineAction([alias(.list)]) == nil && pipelineAction([alias(.define, "c", "ls"), b(.head)]) == nil, "pipelineAction：列出、多塊 → nil")
    check(pipelineAction([b(.changeDirectory) { $0.target = .parent }]) == .cd(.parent), "pipelineAction：原本的切換目錄不變")
    check(pipelineAcceptsInput([rm(["x"])]) && pipelineAcceptsInput([alias(.run, "city")]), "鍵盤輸入：刪除、執行別名")
    check(!pipelineAcceptsInput([alias(.list)]) && !pipelineAcceptsInput([text("a")]) && !pipelineAcceptsInput([b(.readFile) { $0.paths = ["a"] }]), "鍵盤輸入：其他拼塊不開")
    check(pipelineIsWrite([rm(["x"], i: true)]) && !pipelineIsWrite([alias(.define, "c", "ls")]) && !pipelineIsWrite([trace(true)]), "pipelineIsWrite：刪除是寫入，別名、顯示展開不是")

    print("\n== 5. 分類")
    // 階段 08 起共 38 種（完整檢查見 vt-line-blocks 第 5 段）；這裡只確認階段 07 的 33 種
    let k = Array(BlockKind.allCases.prefix(33))
    check(BlockKind.allCases.count >= 33 && Array(k.suffix(4)) == [.splitArguments, .commandType, .alias, .traceExpansion], "階段 07 的 33 種都還在，新的 4 種在第 30～33 個（\(BlockKind.allCases.count)）")
    check(Array(BlockCategory.allCases)[6] == .shell && BlockCategory.shell.title == "Shell 設定", "分類 Shell 設定是第 7 個")
    check(k.filter { $0.category == .shell } == [.alias, .traceExpansion], "Shell 設定：別名、顯示展開")
    check(k.filter { $0.category == .help } == [.manual, .splitArguments, .commandType], "說明：說明文件、拆解參數、指令類型")
    check(Set(k.filter(\.isSession)) == [.alias, .traceExpansion], "isSession")
    check(BlockKind.splitArguments.isSource && BlockKind.commandType.isSource && BlockKind.alias.isSource && !BlockKind.traceExpansion.isSource, "isSource")
    check(k.suffix(4).allSatisfy { !$0.isWrite && !$0.isSink && !$0.isNavigation && !$0.isTerminal }, "新種類不是寫入、sink、目錄、終端機裝置")
    check(CommandTypeMode.allCases.map(\.title) == ["類型（type）", "全部同名的指令（type -a）", "程式位置（which）"], "CommandTypeMode")
    check(AliasMode.allCases.map(\.title) == ["列出全部", "查詢", "建立", "移除", "執行"], "AliasMode")
    check(k.allSatisfy { !$0.title.isEmpty && !$0.symbol.isEmpty && !$0.summary.isEmpty }, "每種都有名稱、圖示、說明")

    try await workspace()
    print(failures == 0 ? "\n全部通過（\(total) 項）" : "\n失敗 \(failures)/\(total) 項")
}

@MainActor func waitIdle(_ m: WorkspaceModel) async {
    for _ in 0..<300 where m.isRunning { try? await Task.sleep(for: .milliseconds(50)) }
}
@MainActor func waitFor(_ seconds: Double, _ cond: () -> Bool) async {
    for _ in 0..<Int(seconds * 20) where !cond() { try? await Task.sleep(for: .milliseconds(50)) }
}

/// 在分頁 m 執行一條管線（和使用者在畫面上操作相同：設定拼塊 → 執行 → 寫入時確認 → 看到詢問後回答），回傳 StepResult 與問題
@MainActor func perform(_ m: WorkspaceModel, _ op: Op) async -> (StepResult?, [String]) {
    var notes: [String] = []
    let pipeline: [Block], answer: String?, mayFail: Bool
    switch op {
    case .run(let p): pipeline = p; answer = nil; mayFail = false
    case .mayFail(let p): pipeline = p; answer = nil; mayFail = true
    case .answer(let p, let a): pipeline = p; answer = a; mayFail = false
    }
    m.blocks = pipeline
    let before = m.log.count, dirBefore = m.cwdDisplay
    guard m.canRun else { return (nil, ["canRun 是 false：\(pipelineDisplay(pipeline) ?? "nil")"]) }
    m.run()
    if pipelineIsWrite(pipeline) {
        if m.pendingConfirmation != pipelineCommand(pipeline) || m.log.count != before {
            notes.append("寫入前應該先等待確認（pending=\(m.pendingConfirmation ?? "nil")）")
        }
        if m.pendingIsDestructive != (pipeline.first?.kind == .remove) { notes.append("pendingIsDestructive 應該只在刪除時是 true") }
        m.confirmRun()
    } else if m.pendingConfirmation != nil {
        notes.append("不是寫入，不應該要求確認")
    }
    if m.acceptsInput != pipelineAcceptsInput(pipeline) { notes.append("acceptsInput 應該是 \(pipelineAcceptsInput(pipeline))") }
    if let answer {
        // 等 rm 的詢問出現再回答（和使用者看到問題才打字相同）
        await waitFor(5) { (m.log.last?.output ?? "").hasSuffix("? ") }
        if !m.isRunning || !m.acceptsInput { notes.append("詢問時應該仍在執行、可以輸入") }
        m.sendInput(answer)
    }
    await waitIdle(m)
    if m.acceptsInput { notes.append("結束後 acceptsInput 應該是 false") }
    guard m.log.count == before + 1, let e = m.log.last else { return (nil, notes + ["應該新增一筆紀錄"]) }
    if e.command != pipelineDisplay(pipeline) { notes.append("紀錄的指令 \(e.command)") }
    if e.directory != dirBefore { notes.append("紀錄的位置 \(e.directory)，應為 \(dirBefore)") }
    var output = e.output
    if let answer {
        // 紀錄裡會顯示使用者打的回答（像終端機一樣）；題目的檢查比對的是指令本身的輸出，所以拿掉這一段
        if output.hasSuffix("? " + answer + "\n") { output.removeLast(answer.count + 1) }
        else { notes.append("紀錄裡應該在詢問後面顯示回答：\(e.output.debugDescription)") }
    }
    var st = step(from: op)!
    if mayFail { st = .mayFail(st) }
    var r = StepResult(step: st, output: output, exitCode: e.exitCode, cwdAfter: m.shell?.cwd ?? "")
    if !mayFail, let code = e.exitCode, code != 0 { r.error = output }
    return (r, notes)
}

/// 用 App 的 WorkspaceTabs 做完第 12 章
@MainActor func workspace() async throws {
    let conn = try await connect()
    print("\n== 6. WorkspaceTabs：用工作區做完第 12 章")
    let prep = try await conn.runCollecting("cd && { " + chapter12.setup + "; }")
    guard prep.exitCode == 0 else { check(false, "準備練習環境：\(prep.stderr)"); return }
    let tabs = WorkspaceTabs(connection: conn)
    await tabs.startFirst()
    let t1 = tabs.selected
    guard let shell = t1.shell else { check(false, "startFirst() 建立工作階段：\(t1.startError ?? "")"); return }

    for ex in chapter12.exercises {
        var results: [StepResult] = [], notes: [String] = []
        for op in chapter12Blocks[ex.label]! {
            let (r, n) = await perform(t1, op); notes += n
            if let r { results.append(r) }
        }
        if t1.aliases != shell.aliases || t1.trace != shell.trace { notes.append("畫面的 aliases／trace 和工作階段不同：\(t1.aliases)、\(t1.trace)") }
        let problems = notes + (try await ex.check(ExerciseContext(session: shell, results: results)))
        check(problems.isEmpty, "第 \(ex.label) 題（別名 \(t1.aliases.map(\.name))、set -x \(t1.trace)）" + (problems.isEmpty ? "" : "：\(problems)"))
    }

    print("\n== 7. 鍵盤輸入")
    let m = t1
    // 用別名包一個會讀輸入的指令：cat 會把收到的每一行印出來，直到結束輸入（Ctrl-D）
    _ = await perform(m, .run([alias(.define, "echoback", "cat")]))
    m.blocks = [alias(.run, "echoback")]
    m.run()
    check(m.isRunning && m.acceptsInput, "執行別名：保持輸入開啟")
    m.sendInput("hello")
    await waitFor(3) { (m.log.last?.output ?? "") == "hello\nhello\n" }
    same(m.log.last?.output, "hello\nhello\n", "送出一行：紀錄顯示打的字，再顯示 cat 印出的")
    check(m.isRunning, "還沒結束輸入：cat 繼續等")
    m.endInput()
    await waitIdle(m)
    check(!m.isRunning && !m.acceptsInput && m.log.last?.exitCode == 0, "結束輸入（Ctrl-D）：cat 結束、結束碼 0")
    m.sendInput("late")
    same(m.log.last?.output, "hello\nhello\n", "結束後再送：不會加到紀錄")
    m.blocks = [alias(.run, "echoback")]
    m.run()
    check(m.acceptsInput, "再執行一次：可以輸入")
    m.stop()
    await waitIdle(m)
    check(!m.acceptsInput && m.log.last?.stopped == true, "停止：輸入一起結束")
    _ = await perform(m, .run([alias(.remove, "echoback")]))
    m.blocks = [text("a")]
    m.run(); await waitIdle(m)
    check(!m.acceptsInput && m.log.last?.output == "a\n", "一般指令不開輸入")
    // 刪除 -i 回答 n：檔案還在
    _ = await perform(m, .run([touch(["testfile"])]))
    let (kept, keptNotes) = await perform(m, .answer([rm(["testfile"], i: true)], "n"))
    let exists = try await conn.runCollecting("test -e ~/testfile && echo yes").stdout
    check(keptNotes.isEmpty && kept?.output.hasPrefix("rm: remove regular empty file 'testfile'?") == true && exists == "yes\n", "rm -i 回答 n：不刪除（\(keptNotes)）")
    _ = try await conn.runCollecting("cd && { " + chapter12.teardown + "; }")

    print("\n== 8. 加入拼塊的規則")
    m.blocks = []
    m.add(.readFile); m.add(.search); m.add(.alias)
    check(m.blocks.map(\.kind) == [.alias], "加入別名 → 只剩這一塊")
    m.add(.search); check(m.blocks.map(\.kind) == [.alias], "別名後面不能加過濾")
    m.add(.saveToFile); check(m.blocks.map(\.kind) == [.alias], "別名後面不能存到檔案")
    m.add(.traceExpansion); check(m.blocks.map(\.kind) == [.traceExpansion], "加入顯示展開 → 只剩這一塊")
    m.add(.head); check(m.blocks.map(\.kind) == [.traceExpansion], "顯示展開後面不能加過濾")
    m.add(.readFile); check(m.blocks.map(\.kind) == [.readFile], "換成資料來源 → 取代")
    m.add(.splitArguments); m.add(.countLines); check(m.blocks.map(\.kind) == [.splitArguments, .countLines], "拆解參數可以接過濾")
    m.add(.commandType); check(m.blocks.map(\.kind) == [.commandType, .countLines], "指令類型取代資料來源、保留過濾")
    m.blocks = [alias(.define, "bad name", "x")]
    check(!m.canRun, "別名名稱不合法：不能執行")
    m.blocks = [args("a; rm x")]
    check(!m.canRun, "拆解參數有 ;：不能執行")
    await conn.close()
}

try await run()
exit(failures == 0 ? 0 : 1)
