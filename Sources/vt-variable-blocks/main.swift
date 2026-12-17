// 驗收 inkling 寫的第 14 章拼塊（變數、變數清單、子 shell、代入變數）與提示字元
// （App/VisualTerminal 的 Block*.swift、Pipeline.swift、WorkspaceModel.swift、WorkspaceTabs.swift 符號連結）：
// 1. 用拼塊重組 linuxfun 第 14 章 11 題，逐字比對指令，並在測試伺服器上執行、套用同一套檢查
// 2. 組裝的邊界情況、分類、加入的規則
// 3. 用 App 的 WorkspaceTabs／WorkspaceModel 做完第 14 章，以及變數、子 shell、PS1 提示字元的行為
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
func text(_ t: String, expand: Bool = false) -> Block { b(.text) { $0.text = t; $0.expandVariables = expand } }
func set(_ n: String, _ v: String, export: Bool = false, expand: Bool = false) -> Block {
    b(.variable) { $0.variableName = n; $0.variableValue = v; $0.exportVariable = export; $0.expandVariables = expand }
}
func export(_ n: String) -> Block { b(.variable) { $0.variableMode = .export; $0.variableName = n } }
func unset(_ n: String) -> Block { b(.variable) { $0.variableMode = .unset; $0.variableName = n } }
func grep(_ t: String) -> Block { b(.search) { $0.text = t; $0.ignoreCase = false } }
func cd(_ p: String) -> Block { b(.changeDirectory) { $0.target = .path; $0.path = p } }
var setAll: Block { b(.listVariables) }
var env: Block { b(.listVariables) { $0.variableScope = .exported } }
var child: Block { b(.childShell) }
var pwd: Block { b(.currentDirectory) }
var then: Block { b(.thenAlways) }
var and: Block { b(.thenSuccess) }
var bg: Block { b(.background) }

let childInput = "echo \"var1=$var1 var2=$var2\""
let chapter14Blocks: [String: [[Block]]] = [
    "1": [[text("Hello $USER", expand: true)]],
    "2": [[set("answer", "42")], [text("$answer", expand: true)]],
    "3": [[set("LANG", "C.UTF-8", export: true)], [set("MyLANG", "$LANG", expand: true)], [text("$MyLANG", expand: true)]],
    "4": [[setAll]],
    "5": [[env]],
    "6a": [[env, grep("answer"), b(.countLines)], [setAll, grep("answer=")]],
    "6b": [[unset("answer")], [text("[$answer]", expand: true)]],
    "7": [[set("var1", "1"), then, set("var2", "2", export: true)]],
    "8": [[child]],
    "9": [[set("varx", "Dumb"), then, set("vary", "do")], [text("${varx}le${vary}re", expand: true)]],
    "10": [[b(.manual) { $0.topic = "bash" }, grep("the current time in 24-hour HH:MM:SS format")], [set("PS1", "\\t \\u@\\h \\W$ ")]],
]

func step(from blocks: [Block]) -> ExerciseStep? {
    if case .cd(let t)? = pipelineAction(blocks) { return .cd(t) }
    if case .trace(let on)? = pipelineAction(blocks) { return .trace(on) }
    guard let c = pipelineRunCommand(blocks) else { return nil }
    let names = pipelineVariableNames(blocks)
    if !names.isEmpty { return .variables(c, names: names) }
    if blocks.contains(where: { $0.kind == .childShell }) { return .runWithInput(c, input: childInput + "\n") }
    return pipelineIsLine(blocks) ? .line(c) : .run(c)
}
func connect() async throws -> SSHConnection {
    try await SSHConnection.connect(host: "127.0.0.1", port: 2222, username: "tester", password: "tester") { _ in true }
}
func kinds(_ m: [Block]) -> [BlockKind] { m.map(\.kind) }

@MainActor func run() async throws {
    print("== 1. 第 14 章：拼塊組出的操作和題目逐字相同")
    var derived: [Exercise] = []
    for ex in chapter14.exercises {
        let ops = chapter14Blocks[ex.label] ?? []
        let steps = ops.compactMap(step(from:)), got = steps.map(\.description), want = ex.steps.map(\.description)
        check(got == want, "第 \(ex.label) 題：\(got.joined(separator: "　"))" + (got == want ? "" : "（應為 \(want)）"))
        derived.append(Exercise(ex.label, ex.question, zh: ex.questionZh, book: ex.bookSolution, steps: steps, note: ex.note, check: ex.check))
    }

    print("\n== 2. 第 14 章：在測試伺服器上用拼塊的操作做練習")
    let conn = try await connect()
    let ch = Chapter(number: 14, title: chapter14.title, setup: chapter14.setup, teardown: chapter14.teardown, exercises: derived)
    for r in try await runChapter(ch, on: conn) {
        check(r.passed, "第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
    }

    print("\n== 3. 組裝的邊界情況")
    same(set("x", "a b").command, "x='a b'", "值有空白")
    same(set("x", "").command, "x=''", "空的值")
    same(set(" x ", " v ").command, "x=' v '", "名稱去掉空白、值保留空白")
    same(set("x", "$(id); rm -rf ~").command, "x='$(id); rm -rf ~'", "惡意的值：單引號")
    same(set("x", "$(id) $USER", expand: true).command, "x=\"\\$(id) $USER\"", "代入變數時也不會執行 $( )")
    same(set("x", "it's").command, "x='it'\\''s'", "值有單引號")
    same(set("PATH", "$PATH:.", expand: true).command, "PATH=\"$PATH:.\"", "課本 14.8 的 PATH")
    same(set("x", "a\nb").command, nil, "值不能有換行")
    for bad in ["", " ", "1x", "a-b", "a b", "a;id", "$x", "a=1"] {
        check([set(bad, "1"), export(bad), unset(bad)].allSatisfy { $0.command == nil } && pipelineVariableNames([set(bad, "1")]).isEmpty, "不合法的名稱「\(bad)」")
    }
    same(export(" var1 ").command, "export var1", "匯出")
    same(unset("var1").command, "unset var1", "移除")
    same(text("$USER").command, "echo '$USER'", "沒開啟代入變數：單引號（課本 14.4）")
    same(text("a $USER\nb", expand: true).command, "echo \"a $USER\nb\"", "代入變數：多行也用 echo")
    same(pipelineCommand([text("a $USER\nb", expand: true), and, pwd]), "echo \"a $USER\nb\" && pwd", "代入變數的多行：沒有 heredoc 的結尾")
    same(pipelineCommand([text("a $USER\nb")]), "cat <<'EOF'\na $USER\nb\nEOF", "沒開啟時多行仍是 heredoc")
    same(b(.text) { $0.text = "a\\t$USER"; $0.expandVariables = true; $0.noNewline = true; $0.interpretEscapes = true }.command, "echo -n -e \"a\\\\t$USER\"", "代入變數和 -n、-e 一起用")
    same(b(.text) { $0.text = "$USER"; $0.expandVariables = true; $0.useBinEcho = true }.command, "/bin/echo \"$USER\"", "代入變數和 /bin/echo")
    same(pipelineCommand([text("$USER", expand: true), b(.saveToFile) { $0.path = "a.txt" }]), "echo \"$USER\" > a.txt", "代入後存檔")
    same(pipelineCommand([set("x", "1"), grep("a")]), nil, "變數後面不能接過濾")
    same(pipelineCommand([set("x", "1"), b(.saveToFile) { $0.path = "a" }]), nil, "變數不能存檔")
    same(pipelineCommand([child, grep("a")]), nil, "子 shell 後面不能接過濾")
    same(pipelineCommand([setAll, grep("a"), b(.saveToFile) { $0.path = "a" }]), "set | grep -F -- a > a", "變數清單可以過濾、存檔")
    same(pipelineCommand([cd("/etc"), and, set("x", "1"), and, child]), "cd /etc && x=1 && bash", "變數與子 shell 可以放在一行裡")
    for k in [set("x", "1"), child] {
        same(pipelineCommand([k, bg]), nil, "\(k.kind.title)不能在背景執行")
        same(pipelineCommand([pwd, and, k, bg]), nil, "含有\(k.kind.title)的整行不能在背景執行")
    }
    same(pipelineCommand([setAll, bg]), "set &", "變數清單可以在背景執行")
    check(pipelineVariableNames([set(" a ", "1"), then, unset("b"), and, export("c"), then, text("$d", expand: true)]) == ["a", "b", "c"], "pipelineVariableNames")
    check(pipelineAcceptsInput([child]) && pipelineAcceptsInput([pwd, and, child]) && !pipelineAcceptsInput([set("x", "1")]) && !pipelineAcceptsInput([setAll]), "鍵盤輸入：子 shell 開啟")
    check(pipelineAcceptsInput([b(.remove)]) && pipelineAcceptsInput([b(.alias) { $0.aliasMode = .run }]) && !pipelineAcceptsInput([b(.remove), bg]), "鍵盤輸入：原本的規則不變")
    check(!pipelineIsWrite([set("x", "1")]) && !pipelineIsWrite([child]) && pipelineAction([set("x", "1")]) == nil, "變數不是寫入、不是目錄操作")

    print("\n== 4. 分類")
    let k = Array(BlockKind.allCases.prefix(41)), new = Array(k.suffix(3))
    check(k.count == 41 && new == [.variable, .listVariables, .childShell], "共 41 種，新的 3 種在最後（\(k.count)）")
    check(k.filter { $0.category == .shell } == [.alias, .traceExpansion] + new && BlockCategory.allCases.count == 8, "都在 Shell 設定")
    check(new.allSatisfy(\.isSource) && new.map(\.isSession) == [true, false, true], "性質：isSource、isSession")
    check(new.allSatisfy { !$0.isWrite && !$0.isSink && !$0.isNavigation && !$0.isTerminal && !$0.isConnector }, "其他性質都是 false")
    check(new.map(\.title) == ["變數", "變數清單", "子 shell（bash）"], "名稱")
    check(k.allSatisfy { !$0.title.isEmpty && !$0.summary.isEmpty && NSImage(systemSymbolName: $0.symbol, accessibilityDescription: nil) != nil }, "每種都有名稱、說明，圖示都存在")
    check(VariableMode.allCases.map(\.title) == ["設定", "匯出", "移除"] && VariableScope.allCases.map(\.title) == ["全部（set）", "已匯出（env）"], "選項名稱")
    let d = Block(kind: .variable)
    check(d.variableMode == .set && !d.exportVariable && !d.expandVariables && d.variableScope == .all && d.command == nil, "預設值")

    try await workspace(conn)
    await conn.close()
    print(failures == 0 ? "\n全部通過（\(total) 項）" : "\n失敗 \(failures)/\(total) 項")
}

@MainActor func waitFor(_ seconds: Double, _ cond: () -> Bool) async {
    for _ in 0..<Int(seconds * 20) where !cond() { try? await Task.sleep(for: .milliseconds(50)) }
}

/// 在分頁 m 執行一行；子 shell 時送出 input 再結束輸入
@MainActor func perform(_ m: WorkspaceModel, _ line: [Block], input: String = childInput) async -> (StepResult?, [String]) {
    var notes: [String] = []
    m.blocks = line
    let before = m.log.count, dirBefore = m.cwdDisplay
    guard m.canRun else { return (nil, ["canRun 是 false：\(pipelineDisplay(line) ?? "nil")"]) }
    m.run()
    if m.pendingConfirmation != nil { notes.append("不應該要求確認"); m.confirmRun() }
    if line.contains(where: { $0.kind == .childShell }) {
        if !m.acceptsInput { notes.append("子 shell 應該可以輸入") }
        m.sendInput(input)
        await waitFor(5) { (m.log.last?.output.split(separator: "\n").count ?? 0) >= 2 }
        m.endInput()
    }
    await waitFor(20) { !m.isRunning }
    guard m.log.count == before + 1, let e = m.log.last else { return (nil, notes + ["應該新增一筆紀錄"]) }
    if e.command != pipelineDisplay(line) { notes.append("紀錄的指令 \(e.command)") }
    if e.directory != dirBefore { notes.append("紀錄的位置 \(e.directory)") }
    if e.running || e.exitCode == nil { notes.append("應該已經結束") }
    if m.variables != m.shell?.variables { notes.append("畫面的變數 \(m.variables) 和工作階段不同") }
    var output = e.output
    // 畫面會顯示打進去的字（和終端機相同）；題目的檢查只看指令的輸出
    if line.contains(where: { $0.kind == .childShell }), output.hasPrefix(input + "\n") { output.removeFirst(input.count + 1) }
    return (StepResult(step: step(from: line)!, output: output, exitCode: e.exitCode, cwdAfter: m.shell?.cwd ?? ""), notes)
}

@MainActor func workspace(_ conn: SSHConnection) async throws {
    print("\n== 5. WorkspaceTabs：用工作區做完第 14 章")
    let tabs = WorkspaceTabs(connection: conn)
    await tabs.startFirst()
    let m = tabs.selected
    guard let shell = m.shell else { check(false, "startFirst()：\(m.startError ?? "")"); return }
    for ex in chapter14.exercises {
        var results: [StepResult] = [], notes: [String] = []
        for line in chapter14Blocks[ex.label]! {
            let (r, n) = await perform(m, line); notes += n
            if let r { results.append(r) }
        }
        let problems = notes + (try await ex.check(ExerciseContext(session: shell, results: results)))
        check(problems.isEmpty, "第 \(ex.label) 題" + (problems.isEmpty ? "" : "：\(problems)"))
    }

    print("\n== 6. 提示字元（PS1）")
    func prompt() async -> String? { await waitFor(5) { m.log.last?.prompt != nil }; return m.log.last?.prompt }
    let pattern = "^[0-9]{2}:[0-9]{2}:[0-9]{2} tester@[^ ]+ "
    check(m.log.allSatisfy { $0.prompt == nil }, "設定 PS1 之前（包括設定的那一筆）沒有自訂提示字元")
    _ = await perform(m, [cd("/etc")])
    var p = await prompt()
    check(p?.range(of: pattern + "~\\$ $", options: .regularExpression) != nil, "切換目錄：提示字元用執行前的位置（\(p ?? "nil")）")
    _ = await perform(m, [cd("/usr"), and, pwd])
    p = await prompt()
    check(p?.range(of: pattern + "etc\\$ $", options: .regularExpression) != nil, "一行多個指令：\(p ?? "nil")")
    m.blocks = [b(.wait) { $0.seconds = 30 }, bg]; m.run()
    p = await prompt()
    check(p?.range(of: pattern + "usr\\$ $", options: .regularExpression) != nil, "背景執行：\(p ?? "nil")")
    m.stopAll()
    _ = await perform(m, [b(.traceExpansion)])
    _ = await perform(m, [pwd]); p = await prompt()
    check(p?.contains("+") == false && m.log.last?.output.contains("+ pwd") == true, "set -x 開啟時，提示字元不會混進追蹤")
    _ = await perform(m, [b(.traceExpansion) { $0.traceOn = false }])
    _ = await perform(m, [set("PS1", "\\[\\033[01;32m\\]\\u\\[\\033[00m\\]> ")])
    _ = await perform(m, [pwd]); p = await prompt()
    check(p == "tester> ", "有顏色的 PS1：只留文字（\(p?.debugDescription ?? "nil")）")
    _ = await perform(m, [unset("PS1")])
    _ = await perform(m, [pwd]); try await Task.sleep(for: .milliseconds(500))
    check(m.log.last?.prompt == nil, "移除 PS1：恢復原本的提示字元")

    print("\n== 7. 變數、子 shell 與分頁")
    _ = await perform(m, [set("a", "1"), and, cd("/tmp"), and, set("b", "$a$a", expand: true)])
    check(shell.cwd == "/tmp" && m.variables.contains(ShellVariable(name: "b", value: "11")), "同一行的後面看得到前面設定的變數，位置也更新")
    var (r, n) = await perform(m, [export("a")])
    check(n.isEmpty && m.variables.contains(ShellVariable(name: "a", value: "1", exported: true)), "匯出已經有的變數")
    (r, n) = await perform(m, [cd("/no-such-dir"), and, set("a", "2")])
    check(r?.exitCode == 1 && m.variables.contains(ShellVariable(name: "a", value: "1", exported: true)), "前一段失敗：變數沒有改變")
    (r, n) = await perform(m, [set("UID", "5")])
    check(r?.output.contains("readonly") == true && !m.variables.contains { $0.name == "UID" }, "唯讀的變數：顯示錯誤、不記住")
    (r, n) = await perform(m, [child], input: "cd /etc; c=3; echo \"[$a][$b]\"")
    check(r?.output == "[1][]\n" && shell.cwd == "/tmp" && !m.variables.contains { $0.name == "c" }, "子 shell 裡的改變不影響外面（\(r?.output ?? "")）")
    (r, n) = await perform(m, [cd("/etc"), and, child], input: "echo \"$PWD $a\"")
    check(r?.output == "/etc 1\n" && shell.cwd == "/etc", "一行裡的子 shell：可以輸入，位置會更新（\(r?.output ?? "")、\(n)）")
    m.blocks = [child]; m.run(); try await Task.sleep(for: .milliseconds(500)); m.stop()
    check(!m.isRunning && !m.acceptsInput && m.log.last?.stopped == true, "停止子 shell")
    m.blocks = [set("a", "9"), and, b(.wait) { $0.seconds = 30 }]; m.run(); try await Task.sleep(for: .milliseconds(500)); m.stop()
    check(shell.variables.contains(ShellVariable(name: "a", value: "1", exported: true)), "中途停止：變數不變")
    let t2 = await tabs.addTab()
    (r, n) = await perform(t2, [text("[$a]", expand: true)])
    check(r?.output == "[]\n" && t2.variables.isEmpty, "新的分頁有自己的變數")
    _ = await perform(m, [unset("HOME")])
    (r, n) = await perform(m, [text("[$HOME]", expand: true)])
    check(r?.output == "[]\n", "登入時就有的變數也能移除")
    m.blocks = [b(.changeDirectory) { $0.target = .home }]; m.run(); await waitFor(5) { !m.isRunning }
    check(m.cwdDisplay == "~", "移除 HOME 之後仍能回家目錄")

    print("\n== 8. 加入的規則")
    func expectKinds(_ want: [BlockKind], _ name: String) { check(kinds(m.blocks) == want, "\(name)\(kinds(m.blocks) == want ? "" : "：\(kinds(m.blocks))")") }
    for kind in [BlockKind.variable, .childShell] {
        m.clearBlocks(); m.add(.readFile); m.add(.search); m.add(kind); expectKinds([kind], "加入\(kind.title)：換掉整段")
        m.add(.search); m.add(.saveToFile); m.add(.background); expectKinds([kind], "\(kind.title)後面不能接過濾、存檔、背景執行")
        m.add(.thenSuccess); m.add(kind); m.add(.background); expectKinds([kind, .thenSuccess, kind], "可以用連接拼塊接下一段，整行不能背景執行")
        m.blocks = [b(.wait), bg]; m.add(kind); expectKinds([kind], "換成\(kind.title)：背景執行一起拿掉")
        m.add(.currentDirectory); expectKinds([.currentDirectory], "換成其他資料來源")
    }
    m.clearBlocks(); m.add(.listVariables); m.add(.search); m.add(.background); expectKinds([.listVariables, .search, .background], "變數清單可以過濾、背景執行")
}

try await run()
exit(failures == 0 ? 0 : 1)
