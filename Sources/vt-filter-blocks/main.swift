// 驗收 inkling 寫的第 19 章拼塊：cut、tr、comm、tee、who、ifconfig，以及搜尋、取代、排序、計算、去除重複的新選項
// （App/VisualTerminal 的 Block*.swift、Pipeline.swift、WorkspaceModel.swift、WorkspaceTabs.swift 符號連結）：
// 1. 用拼塊重組 linuxfun 第 19 章 8 題，逐字比對，並在測試伺服器上執行、套用同一套檢查
// 2. 課本 19.2～19.12 的例子（實際執行並比對輸出）、不完整的設定、分類
// 3. 用 App 的 WorkspaceTabs／WorkspaceModel 做完第 19 章（第 2 題用兩個分頁），以及 tee 的確認與加入的規則
import AppKit
import Foundation
import VisualTerminalCore
import VisualTerminalExercises

var failures = 0, total = 0
@MainActor func check(_ ok: Bool, _ name: String) { total += 1; print(ok ? "✅" : "❌", name); if !ok { failures += 1 } }
@MainActor func same(_ got: String?, _ want: String?, _ name: String) { check(got == want, name + (got == want ? "：\(want ?? "nil")" : "：\(got ?? "nil")（應為 \(want ?? "nil")）")) }
func b(_ k: BlockKind, _ f: (inout Block) -> Void = { _ in }) -> Block { var x = Block(kind: k); f(&x); return x }
func ls(_ p: String...) -> Block { b(.listDirectory) { $0.paths = p } }
func read(_ p: String...) -> Block { b(.readFile) { $0.paths = p } }
func text(_ t: String) -> Block { b(.text) { $0.text = t } }
func save(_ p: String) -> Block { b(.saveToFile) { $0.path = p } }
func grep(_ t: String, i: Bool = false, _ m: ContextMode = .none, _ n: Int = 1) -> Block { b(.search) { $0.text = t; $0.ignoreCase = i; $0.contextMode = m; $0.contextLines = n } }
func cut(_ d: String, _ f: String) -> Block { b(.cutColumns) { $0.delimiter = d; $0.columnList = f } }
func chars(_ f: String) -> Block { b(.cutColumns) { $0.cutByCharacter = true; $0.columnList = f } }
func tr(_ m: TranslateMode, _ a: String, _ z: String = "") -> Block { b(.translate) { $0.translateMode = m; $0.text = a; $0.replacement = z } }
func comm(_ p: String, _ m: CompareMode = .onlyInput) -> Block { b(.compareLines) { $0.path = p; $0.compareMode = m } }
func tee(_ p: String, append: Bool = false) -> Block { b(.tee) { $0.path = p; $0.append = append } }
func sort(_ k: Int = 0, n: Bool = false, r: Bool = false) -> Block { b(.sort) { $0.sortColumn = k; $0.numeric = n; $0.reverse = r } }
func uniq(_ m: UniqueMode) -> Block { b(.unique) { $0.uniqueMode = m } }
func count(_ m: CountMode) -> Block { b(.countLines) { $0.countMode = m } }
var who: Block { b(.onlineUsers) }
var net: Block { b(.networkInfo) }

enum Op { case run([Block]), terminal, stop }
let messy = "This is, yes really! , a text with ?&* too many str$ange# characters ;-)"
let chapter19Blocks: [String: [Op]] = [
    "1": [.run([read("/etc/passwd"), grep("bash"), cut(":", "1"), sort(), save("bashusers.txt")]), .run([read("bashusers.txt")])],
    "2": [.terminal, .run([who, cut(" ", "1"), sort(), save("onlineusers.txt")]), .run([read("onlineusers.txt")]), .stop],
    "3": [.run([ls("/etc"), grep("conf")])],
    "4": [.run([ls("/etc"), grep("conf", i: true), sort()])],
    "5": [.run([net]), .run([net, b(.head) { $0.count = 2 }, grep("inet "), tr(.squeeze, " "), cut(" ", "3,5")])],
    "6": [.run([text(messy), save("text")]), .run([read("text"), tr(.delete, ",!$?.*&^%#@;()-")]), .run([read("text"), tr(.keep, "a-zA-Z \\n")])],
    "7": [.run([text("it is very cold today without the sun"), save("text2")]), .run([read("text2"), tr(.replace, " ", "\\n")])],
    "8": [.run([text("The zun is shining today"), save("text")]), .run([text("is\nshining\nsun\nthe"), save("DICT")]),
          .run([read("text"), tr(.replace, "A-Z ", "a-z\\n"), sort(), uniq(.adjacent), comm("DICT")])],
]
let device = b(.terminalDevice)

func step(from op: Op) -> ExerciseStep? {
    switch op {
    case .run(let p): return pipelineRunCommand(p).map(ExerciseStep.run)
    case .terminal: return pipelineRunCommand([device]).map(ExerciseStep.startTerminal)
    case .stop: return .stop
    }
}
func connect() async throws -> SSHConnection {
    try await SSHConnection.connect(host: "127.0.0.1", port: 2222, username: "tester", password: "tester") { _ in true }
}
func kinds(_ m: [Block]) -> [BlockKind] { m.map(\.kind) }

@MainActor func run() async throws {
    print("== 1. 第 19 章：拼塊組出的操作和題目逐字相同")
    var derived: [Exercise] = []
    for ex in chapter19.exercises {
        let steps = (chapter19Blocks[ex.label] ?? []).compactMap(step(from:))
        let got = steps.map(\.description), want = ex.steps.map(\.description)
        check(got == want, "第 \(ex.label) 題：\(got.joined(separator: "　"))" + (got == want ? "" : "（應為 \(want)）"))
        derived.append(Exercise(ex.label, ex.question, zh: ex.questionZh, book: ex.bookSolution, steps: steps, note: ex.note, check: ex.check))
    }

    print("\n== 2. 第 19 章：在測試伺服器上用拼塊的操作做練習")
    let conn = try await connect()
    for r in try await runChapter(Chapter(number: 19, title: chapter19.title, setup: chapter19.setup, teardown: chapter19.teardown, exercises: derived), on: conn) {
        check(r.passed, "第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
    }

    print("\n== 3. 課本的例子（實際執行）")
    func example(_ input: String, _ f: [Block], _ cmd: String, _ want: String) async throws {
        let p = [text(input)] + f, got = f.compactMap(\.command).joined(separator: " | ")
        let r = try await conn.runCollecting(pipelineRunCommand(p) ?? "false")
        check(got == cmd && r.stdout == want, "\(cmd)" + (got == cmd && r.stdout == want ? "" : "：\(got) → \(r.stdout.debugDescription) \(r.stderr)"))
    }
    let tennis = "Amelie Mauresmo, Fra\nKim Clijsters, BEL\nJustine Henin, Bel\nSerena Williams, usa\nVenus Williams, USA"
    let L = tennis.split(separator: "\n").map { String($0) + "\n" }
    try await example(tennis, [grep("Henin", .after)], "grep -F -A1 -- Henin", L[2] + L[3])
    try await example(tennis, [grep("Henin", .before)], "grep -F -B1 -- Henin", L[1] + L[2])
    try await example(tennis, [grep("henin", i: true, .both, 2)], "grep -i -F -C2 -- henin", tennis + "\n")
    try await example(tennis, [cut(" ", "1")], "cut -d' ' -f1", "Amelie\nKim\nJustine\nSerena\nVenus\n")
    try await example(tennis, [chars("2-4")], "cut -c2-4", "mel\nim \nust\nere\nenu\n")
    try await example("a\tb\tc", [cut("", "2-")], "cut -f2-", "b\tc\n")
    try await example("a;b;c", [cut(";", " 1,3 ")], "cut -d';' -f1,3", "a;c\n")
    try await example("one\ntwo", [tr(.replace, "e", "E")], "tr e E", "onE\ntwo\n")
    try await example("one\ntwo", [tr(.replace, "a-z", "A-Z")], "tr a-z A-Z", "ONE\nTWO\n")
    try await example("one\ntwo", [tr(.replace, "\\n", " ")], "tr '\\n' ' '", "one two ")
    try await example("one   two  three", [tr(.squeeze, " ")], "tr -s ' '", "one two three\n")
    try await example("one\ntwo", [tr(.replace, "a-z", "n-za-m")], "tr a-z n-za-m", "bar\ngjb\n")
    try await example("level-e", [tr(.delete, "-e")], "tr -d -- -e", "lvl\n")
    try await example("a-b_c", [tr(.keep, "-a")], "tr -cd -- -a", "a-")
    try await example("a-b", [tr(.replace, "-", "+")], "tr -- - +", "a+b\n")
    try await example("a b\nc", [count(.lines)], "wc -l", "2\n")
    try await example("a b\nc", [count(.words)], "wc -w", "3\n")
    try await example("a b\nc", [count(.bytes)], "wc -c", "6\n")
    try await example("a b\nc", [count(.all), tr(.squeeze, " ")], "wc | tr -s ' '", " 2 3 6\n")
    let countries = "France, Paris, 60\nItaly, Rome, 50\nGermany, Berlin, 100"
    try await example(countries, [sort(2)], "sort -k2", "Germany, Berlin, 100\nFrance, Paris, 60\nItaly, Rome, 50\n")
    try await example(countries, [sort(3, n: true)], "sort -n -k3", "Italy, Rome, 50\nFrance, Paris, 60\nGermany, Berlin, 100\n")
    try await example(countries, [sort(3, n: true, r: true)], "sort -r -n -k3", "Germany, Berlin, 100\nFrance, Paris, 60\nItaly, Rome, 50\n")
    let music = "Queen\nBrel\nQueen\nAbba"
    try await example(music, [sort(), uniq(.adjacent)], "sort | uniq", "Abba\nBrel\nQueen\n")
    try await example(music, [sort(), uniq(.counted), tr(.squeeze, " ")], "sort | uniq -c | tr -s ' '", " 1 Abba\n 1 Brel\n 2 Queen\n")
    try await example(music, [uniq(.sorted)], "sort -u", "Abba\nBrel\nQueen\n")
    try await example("level5 level7", [b(.replace) { $0.text = "level"; $0.replacement = "jump"; $0.replaceAll = false }], "sed s/level/jump/", "jump5 level7\n")
    try await example("level5 level7", [b(.replace) { $0.text = "level"; $0.replacement = "jump" }], "sed s/level/jump/g", "jump5 jump7\n")
    let list2 = "Abba\\nCure\\nQueen\\nTurner\\n"
    _ = try await conn.runCollecting("printf '\(list2)' > /tmp/vt-list2; rm -f /tmp/vt-tee")
    let list1 = "Abba\nBowie\nCure\nQueen\nSweet"
    try await example(list1, [comm("/tmp/vt-list2", .common)], "comm -12 - /tmp/vt-list2", "Abba\nCure\nQueen\n")
    try await example(list1, [comm("/tmp/vt-list2", .onlyFile)], "comm -13 - /tmp/vt-list2", "Turner\n")
    try await example(list1, [comm("/tmp/vt-list2")], "comm -23 - /tmp/vt-list2", "Bowie\nSweet\n")
    try await example(list1, [comm("/tmp/vt-list2", .all)], "comm - /tmp/vt-list2", "\t\tAbba\nBowie\n\t\tCure\n\t\tQueen\nSweet\n\tTurner\n")
    try await example("b\na", [tee("/tmp/vt-tee"), sort(), tee("/tmp/vt-tee", append: true)], "tee /tmp/vt-tee | sort | tee -a /tmp/vt-tee", "a\nb\n")
    let teed = try await conn.runCollecting("cat /tmp/vt-tee; rm -f /tmp/vt-tee /tmp/vt-list2").stdout
    check(teed == "b\na\na\nb\n", "tee 寫入的檔案：\(teed.debugDescription)")

    print("\n== 4. 不完整的設定與分類")
    for (name, x) in [("cut 兩個字元", cut("ab", "1")), ("cut 沒填欄位", cut(":", " ")), ("cut 欄位 0", cut(":", "0")), ("cut 惡意", cut(":", "1;id")), ("cut 中文分隔", cut("，", "1")), ("cut 換行", cut("\n", "1")),
                      ("tr 沒填", tr(.delete, "")), ("tr 沒填換成", tr(.replace, "a")), ("comm 沒填", comm(" ")), ("tee 沒填", tee(" ")), ("前後 0 行", grep("a", .after, 0))] {
        same(x.command, nil, "不能執行：\(name)")
    }
    same(tr(.delete, "$(id)").command, "tr -d '$(id)'", "tr 加引號")
    same(tee("-x y").command, "tee -- '-x y'", "tee：- 開頭與空白"); same(comm("-x").command, "comm -23 -- - -x", "comm：- 開頭"); same(tee("~/a").command, "tee ~/a", "tee：~")
    same(b(.networkInfo) { $0.networkTool = .ip }.command, "ip addr", "ip addr"); same(net.command, "/sbin/ifconfig", "ifconfig"); same(who.command, "who", "who")
    same(pipelineCommand([who, b(.errorOutput), cut(" ", "1"), b(.errorOutput) { $0.errorMode = .merge }]), "who 2> /dev/null | cut -d' ' -f1 2>&1", "可以接錯誤訊息")
    same(pipelineCommand([tee("a")]), nil, "tee 不能放最前面")
    let k = Array(BlockKind.allCases.prefix(53)), new = Array(k.suffix(6))
    check(k.count == 53 && new == [.cutColumns, .translate, .compareLines, .tee, .onlineUsers, .networkInfo], "共 53 種，新的 6 種在最後")
    check(new.map(\.category) == [.filter, .filter, .filter, .filter, .source, .source] && new.map(\.isSource) == [false, false, false, false, true, true] && new.allSatisfy { !$0.isWrite && !$0.isSink && !$0.isSession && !$0.isAlone }, "分類與性質")
    check(new.map(\.title) == ["取出欄位（cut）", "轉換字元（tr）", "比較清單（comm）", "同時存檔（tee）", "登入的使用者", "網路設定"], "名稱（第 27 章加上 w 後，登入的使用者拿掉（who））")
    check(k.filter(\.writesFile) == k.filter { $0.isWrite || $0 == .tee } && k.filter(\.writesFile).count == k.filter(\.isWrite).count + 1, "writesFile")
    check(new.allSatisfy { !$0.summary.isEmpty && NSImage(systemSymbolName: $0.symbol, accessibilityDescription: nil) != nil }, "說明與圖示")
    check(TranslateMode.allCases.map(\.title) == ["換成", "刪除（-d）", "只保留（-cd）", "合併重複（-s）"] && CompareMode.allCases.count == 4 && CountMode.allCases.count == 4 && UniqueMode.allCases.count == 3 && ContextMode.allCases.count == 4 && NetworkTool.allCases.map(\.title) == ["ifconfig", "ip addr"], "選項")

    try await workspace(conn)
    await conn.close()
    print(failures == 0 ? "\n全部通過（\(total) 項）" : "\n失敗 \(failures)/\(total) 項")
}

@MainActor func waitFor(_ seconds: Double, _ cond: () -> Bool) async {
    for _ in 0..<Int(seconds * 20) where !cond() { try? await Task.sleep(for: .milliseconds(50)) }
}

@MainActor func perform(_ m: WorkspaceModel, _ line: [Block]) async -> (output: String, code: Int32?)? {
    m.blocks = line
    let before = m.log.count, writes = line.contains { $0.kind.isSink || $0.kind == .tee || $0.kind.isWrite }
    guard m.canRun else { print("   canRun 是 false：\(pipelineDisplay(line) ?? "nil")"); return nil }
    m.run()
    if writes != (m.pendingConfirmation != nil) { print("   確認不對：\(m.pendingConfirmation ?? "nil")"); return nil }
    m.confirmRun()
    await waitFor(20) { !m.isRunning }
    guard m.log.count == before + 1, let e = m.log.last, !e.running, e.command == pipelineDisplay(line) else { print("   紀錄 \(before) → \(m.log.count)"); return nil }
    return (e.output, e.exitCode)
}

@MainActor func workspace(_ conn: SSHConnection) async throws {
    print("\n== 5. WorkspaceTabs：用工作區做完第 19 章")
    let tabs = WorkspaceTabs(connection: conn)
    await tabs.startFirst()
    let m = tabs.selected
    guard let shell = m.shell else { check(false, "startFirst()：\(m.startError ?? "")"); return }
    check(try await conn.runCollecting(chapter19.setup).exitCode == 0, "開始前沒有練習檔")
    for ex in chapter19.exercises {
        var results: [StepResult] = [], second: WorkspaceModel?
        for op in chapter19Blocks[ex.label]! {
            switch op {
            case .run(let p):
                if let r = await perform(m, p) { results.append(StepResult(step: step(from: op)!, output: r.output, exitCode: r.code)) }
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

    print("\n== 6. tee 的確認與加入的規則")
    m.blocks = [text("x"), tee("text"), sort()]; let logged = m.log.count; m.run()
    check(m.pendingConfirmation == "echo x | tee text | sort" && m.log.count == logged && !m.pendingIsDestructive, "tee：執行前先確認")
    m.cancelConfirmation()
    let kept = try await conn.runCollecting("cat ~/text").stdout
    check(kept == "The zun is shining today\n", "取消：檔案沒有被改掉")
    check(pipelineIsWrite([ls(), b(.thenAlways), ls(), tee("a")]) && !pipelineIsWrite([ls(), cut(":", "1")]), "pipelineIsWrite")
    let clean = try await conn.runCollecting(chapter19.teardown); check(clean.exitCode == 0, "清理")

    func expectKinds(_ want: [BlockKind], _ name: String) { check(kinds(m.blocks) == want, "\(name)\(kinds(m.blocks) == want ? "" : "：\(kinds(m.blocks))")") }
    m.blocks = []; m.add(.onlineUsers); m.add(.cutColumns); m.add(.translate); m.add(.compareLines); m.add(.tee); m.add(.saveToFile)
    expectKinds([.onlineUsers, .cutColumns, .translate, .compareLines, .tee, .saveToFile], "依序接在後面")
    m.add(.networkInfo); expectKinds([.networkInfo, .cutColumns, .translate, .compareLines, .tee, .saveToFile], "換資料來源")
    check(m.canMove(m.blocks[4].id, up: true) && m.canMove(m.blocks[1].id, up: false) && !m.canMove(m.blocks[1].id, up: true), "過濾拼塊可以上下移動")
    m.move(m.blocks[4].id, up: true); expectKinds([.networkInfo, .cutColumns, .translate, .tee, .compareLines, .saveToFile], "上移 tee")
    m.blocks = [b(.remove) { $0.paths = ["a"] }]; m.add(.tee); expectKinds([.remove], "刪除後面不能接 tee")
}

try await run()
exit(failures == 0 ? 0 : 1)
