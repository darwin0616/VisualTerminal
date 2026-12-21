// 驗收 inkling 寫的第 21 章功能：搜尋的種類與 -w、取代與「修改檔案內容」的正規表示式、批次改名的 g／i／-n、重複執行的 :s/舊/新
// （App/VisualTerminal 的 Block*.swift、Pipeline.swift、WorkspaceModel.swift、WorkspaceTabs.swift 符號連結）：
// 1. 用拼塊重組第 21 章 11 題（課本 21.2～21.5 的例子），逐字比對，並在測試伺服器上執行、套用同一套檢查
// 2. 每一種選項的指令、不能執行的設定、分類
// 3. 用 App 的 WorkspaceModel 做完 11 題，以及取代失敗、只預覽不確認、修改檔案前先確認
import AppKit
import Foundation
import VisualTerminalCore
import VisualTerminalExercises

var failures = 0, total = 0
@MainActor func check(_ ok: Bool, _ name: String) { total += 1; print(ok ? "✅" : "❌", name); if !ok { failures += 1 } }
@MainActor func same(_ got: String?, _ want: String?, _ name: String) { check(got == want, name + (got == want ? "：\(want ?? "nil")" : "：\(got ?? "nil")（應為 \(want ?? "nil")）")) }
func b(_ k: BlockKind, _ f: (inout Block) -> Void = { _ in }) -> Block { var x = Block(kind: k); f(&x); return x }
func read(_ p: String) -> Block { b(.readFile) { $0.paths = [p] } }
func text(_ t: String, escapes: Bool = false) -> Block { b(.text) { $0.text = t; $0.interpretEscapes = escapes } }
func save(_ p: String) -> Block { b(.saveToFile) { $0.path = p } }
func touch(_ p: String...) -> Block { b(.touchFile) { $0.paths = p } }
func ls(_ p: String...) -> Block { b(.listDirectory) { $0.paths = p.isEmpty ? [""] : p } }
func grep(_ t: String, _ s: RegexSyntax? = nil, w: Bool = false) -> Block {
    b(.search) { $0.text = t; $0.ignoreCase = false; $0.wholeWord = w; if let s { $0.useRegex = true; $0.regexSyntax = s } }
}
func sed(_ find: String, _ to: String, _ s: RegexSyntax? = nil, g: Bool = false, i: Bool = false) -> Block {
    b(.replace) { $0.text = find; $0.replacement = to; $0.replaceAll = g; $0.replaceIgnoreCase = i; if let s { $0.replaceRegex = true; $0.regexSyntax = s } }
}
func edit(_ path: String, _ find: String, _ to: String) -> Block { b(.editFile) { $0.paths = [path]; $0.text = find; $0.replacement = to; $0.replaceAll = false } }
func ren(_ find: String, _ to: String, _ paths: [String], regex: Bool = false, g: Bool = false, i: Bool = false, n: Bool = false) -> Block {
    b(.rename) { $0.text = find; $0.replacement = to; $0.paths = paths; $0.onlyAtEnd = false; $0.replaceRegex = regex; $0.renameAll = g; $0.replaceIgnoreCase = i; $0.renamePreview = n }
}
func again(_ m: RepeatMode, _ t: String = "", sub: (String, String)? = nil) -> Block {
    b(.historyRepeat) { $0.repeatMode = m; $0.repeatText = t; if let sub { $0.substituteOn = true; $0.substituteOld = sub.0; $0.substituteNew = sub.1 } }
}
func cd(_ p: String) -> Block { b(.changeDirectory) { if p == ".." { $0.target = .parent } else { $0.path = p } } }
func mkdir(_ p: String) -> Block { b(.makeDirectory) { $0.path = p } }

enum Op { case run([Block]), fail([Block]), one(Block) }
let names5 = "Tania\nLaura\nValentina\nFleur\nFloor"
let chapter21Blocks: [String: [Op]] = [
    "1": ["u", "e", "i", "a", "ia", "in"].map { .run([read("names"), grep($0)]) },
    "2": [.run([read("list"), grep("i|a", .extended)]), .fail([read("list"), grep("i|a", .basic)]), .run([read("list"), grep("i\\|a", .basic)])],
    "3": [.run([read("list2"), grep("o*", .extended)]), .run([read("list2"), grep("o+", .extended)])],
    "4": [.run([text(names5), save("names")])] + ["a$", "r$", "^Val", "^F"].map { .run([read("names"), grep($0, .basic)]) },
    "5": [.run([read("text"), grep("over")]), .run([read("text"), grep("\\bover\\b", .basic)]), .run([read("text"), grep("over", w: true)])],
    "6": [.one(cd("ren")), .run([ren("TXT", "text", ["*"])]), .run([ren("text", "txt", ["*.text"])]), .run([ls()]),
          .run([touch("atxt.txt")]), .run([ren("txt", "problem", ["atxt.txt"])]), .run([ls()])],
    "7": [.run([touch("aTXT.TXT")]), .run([ren("TXT", "txt", ["aTXT.TXT"], g: true, n: true)]), .run([touch("file1.text", "file2.TEXT", "file3.txt")]),
          .run([ren(".text", ".txt", ["*"], regex: true, i: true)]), .run([touch("really.txt.txt")]), .run([ren(".txt$", ".TXT", ["*.txt"], regex: true)]), .run([ls("*.TXT")]), .one(cd(".."))],
    "8": [.run([text("Sunday"), sed("Sun", "Mon")]), .run([text("Sunday"), save("today")]), .run([edit("today", "Sun", "Mon")]), .run([read("today")])],
    "9": [.run([text("Sunday"), sed("Sun", "&&", .basic)]), .run([text("Sunday"), sed("day", "&&", .basic)]), .run([text("Sunday"), sed("\\(Sun\\)", "\\1ny", .basic)]),
          .run([text("Sunday"), sed("\\(Sun\\)", "\\1ny \\1", .basic)]), .run([text("2014-04-01"), sed("....-..-..", "YYYY-MM-DD", .basic)]),
          .run([text("abcd-ef-gh"), sed("....-..-..", "YYYY-MM-DD", .basic)]), .run([text("2014-04-01"), sed("\\(....\\)-\\(..\\)-\\(..\\)", "\\1+\\2+\\3", .basic)]),
          .run([text("2014-04-01"), sed("\\(....\\)-\\(..\\)-\\(..\\)", "\\3:\\2:\\1", .basic)])],
    "10": [.run([text("today\\tis\\twarm", escapes: true), sed("\\s", " ", .basic, g: true)]), .run([read("list2"), grep("ooo?", .extended)]), .run([read("list2"), sed("ooo\\?", "A", .basic)]),
           .run([read("list2"), grep("o{3}", .extended)]), .run([read("list2"), sed("o\\{3\\}", "A", .basic)]), .run([read("list2"), grep("o{2,3}", .extended)]),
           .run([read("list2"), grep("o\\{2,3\\}", .basic)]), .run([read("list2"), sed("o\\{2,3\\}", "A", .basic)])],
    "11": [.run([mkdir("hist")]), .one(cd("hist")), .run([touch("file1", "file2", "file3")]), .run([b(.listDirectory) { $0.paths = ["file1"]; $0.longFormat = true }]),
           .one(again(.prefix, "l")), .one(again(.prefix, "l", sub: ("1", "3"))), .one(again(.last, sub: ("3", "2"))), .one(cd(".."))],
]

func step(from op: Op) -> ExerciseStep? {
    switch op {
    case .run(let p): return pipelineRunCommand(p).map(ExerciseStep.run)
    case .fail(let p): return pipelineRunCommand(p).map { .mayFail(.run($0)) }
    case .one(let x):
        switch x.directoryAction {
        case .cd(let t)?: return .cd(t)
        case .again(let e)?: return .again(e)
        default: return nil
        }
    }
}
func connect() async throws -> SSHConnection {
    try await SSHConnection.connect(host: "127.0.0.1", port: 2222, username: "tester", password: "tester") { _ in true }
}

@MainActor func run() async throws {
    print("== 1. 第 21 章：拼塊組出的操作和題目逐字相同")
    var derived: [Exercise] = []
    for ex in chapter21.exercises {
        let steps = (chapter21Blocks[ex.label] ?? []).compactMap(step(from:))
        let got = steps.map(\.description), want = ex.steps.map(\.description)
        check(got == want, "第 \(ex.label) 題：\(got.joined(separator: "　"))" + (got == want ? "" : "（應為 \(want)）"))
        derived.append(Exercise(ex.label, ex.question, zh: ex.questionZh, book: ex.bookSolution, steps: steps, note: ex.note, check: ex.check))
    }

    print("\n== 2. 第 21 章：在測試伺服器上用拼塊的操作做練習")
    let conn = try await connect()
    for r in try await runChapter(Chapter(number: 21, title: chapter21.title, setup: chapter21.setup, teardown: chapter21.teardown, exercises: derived), on: conn) {
        check(r.passed, "第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
    }

    print("\n== 3. 指令")
    same(grep("a").command, "grep -F -- a", "預設：照字面"); same(grep("a", .perl, w: true).command, "grep -w -P -- a", "Perl、整個單字")
    same(b(.search) { $0.text = "x"; $0.invert = true; $0.useRegex = true; $0.regexSyntax = .basic; $0.contextMode = .after }.command, "grep -i -v -G -A1 -- x", "選項的順序")
    same(b(.replace) { $0.text = "a.b"; $0.replacement = "&" }.command, "sed 's/a\\.b/\\&/g'", "取代：預設照字面（和以前相同）")
    same(sed("a.b", "x", g: true, i: true).command, "sed 's/a\\.b/x/gI'", "照字面也能不分大小寫")
    same(sed("a/b", "&", .extended).command, "sed -E 's|a/b|&|'", "內容有 / 時改用 |")
    same(sed("(a|b)+", "<\\1>", .extended, g: true).command, "sed -E 's/(a|b)+/<\\1>/g'", "延伸 ERE")
    same(sed("a", "b", .perl).command, nil, "sed 不能用 Perl"); same(sed("a\nb", "c", .basic).command, nil, "取代：換行")
    same(edit("a b", "x", "y").command, "sed -i s/x/y/ 'a b'", "修改檔案內容"); same(edit("-z", "x", "y").command, "sed -i s/x/y/ -- -z", "修改檔案內容：- 開頭")
    same(b(.editFile) { $0.paths = ["*.conf", "b"]; $0.text = "x"; $0.replaceRegex = true; $0.regexSyntax = .extended }.command, "sed -i -E s/x//g *.conf b", "萬用字元、ERE")
    same(b(.editFile) { $0.text = "x" }.command, nil, "修改檔案內容：沒有檔案")
    same(b(.rename) { $0.text = ".conf"; $0.replacement = ".bak"; $0.paths = ["*"] }.command, "rename 's/\\.conf$/.bak/' *", "批次改名：預設（和以前相同）")
    same(ren("a/b", "$1", ["x"], regex: true, g: true, i: true, n: true).command, "rename -n 's|a/b|$1|gi' x", "批次改名：Perl、g、i、-n")
    same(again(.last, sub: ("a", "b")).displayCommand, "!!:s/a/b", "!!:s/a/b"); same(b(.historyRepeat) { $0.repeatMode = .number; $0.repeatNumber = 0; $0.substituteOn = true; $0.substituteOld = "a" }.displayCommand, nil, "編號沒填")
    b(.historyRepeat) { $0.repeatMode = .number; $0.repeatNumber = 5; $0.substituteOn = true; $0.substituteOld = "1" }.displayCommand.map { same($0, "!5:s/1/", "新文字可以是空的") }
    for (o, n) in [("", "x"), ("a/b", "c"), ("a", "b/c")] { same(again(.last, sub: (o, n)).displayCommand, nil, "不能取代：\(o.debugDescription) → \(n.debugDescription)") }
    same(again(.prefix, "l").displayCommand, "!l", "沒開取代：和以前相同")
    let subst = blocksSubstituting([read("file1"), grep("1")], "1", "3")
    check(subst?.map(\.command) == ["cat file3", "grep -F -- 1"] && subst?[0].id != nil, "blocksSubstituting：只換第一個")
    check(blocksSubstituting([grep("ab")], "x", "y") == nil && blocksSubstituting([grep("ab")], "", "y") == nil, "blocksSubstituting：沒有符合")

    print("\n== 4. 分類與規則")
    let k = Array(BlockKind.allCases.prefix(61))
    check(k.count == 61 && k.last == .editFile && BlockKind.editFile.category == .file && BlockKind.editFile.isSource && BlockKind.editFile.isWrite && BlockKind.editFile.writesFile, "共 61 種，修改檔案內容在最後")
    check(BlockKind.editFile.title == "修改檔案內容（sed -i）" && NSImage(systemSymbolName: BlockKind.editFile.symbol, accessibilityDescription: nil) != nil, "名稱與圖示")
    check(RegexSyntax.allCases.map(\.title) == ["基本（BRE）", "延伸（ERE）", "Perl（PCRE）"], "種類")
    check(Block(kind: .editFile).usesWildcards && pipelineIsWrite([edit("a", "b", "c")]) && !pipelineIsDestructive([edit("a", "b", "c")]), "修改檔案內容要確認")
    check(!pipelineIsWrite([ren("a", "b", ["x"], n: true)]) && pipelineIsWrite([ren("a", "b", ["x"])]), "只預覽不用確認")
    check(pipelineIsWrite([ls(), b(.thenAlways), ren("a", "b", ["x"], n: true)]) == false && pipelineIsWrite([ren("a", "b", ["x"], n: true), b(.thenAlways), ren("a", "b", ["x"])]), "一行多個指令")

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

@MainActor func workspace(_ conn: SSHConnection) async throws {
    print("\n== 5. 用工作區做完第 21 章")
    let tabs = WorkspaceTabs(connection: conn)
    await tabs.startFirst()
    let m = tabs.selected
    guard let shell = m.shell else { check(false, "startFirst()：\(m.startError ?? "")"); return }
    check(try await conn.runCollecting("cd && { " + chapter21.setup + "; }").exitCode == 0, "建立練習檔")
    for ex in chapter21.exercises {
        var results: [StepResult] = []
        for op in chapter21Blocks[ex.label]! {
            let line: [Block]
            switch op { case .run(let p), .fail(let p): line = p; case .one(let x): line = [x] }
            if let e = await perform(m, line) { results.append(StepResult(step: step(from: op)!, output: e.output, exitCode: e.exitCode)) }
        }
        var problems = results.count == ex.steps.count ? [] : ["少了 \(ex.steps.count - results.count) 個結果"]
        if problems.isEmpty { problems = try await ex.check(ExerciseContext(session: shell, results: results)) }
        check(problems.isEmpty, "第 \(ex.label) 題" + (problems.isEmpty ? "" : "：\(problems)"))
    }
    let shown = m.log.suffix(3).map(\.command)
    check(shown == ["ls -l file3", "ls -l file2", "cd .."], "紀錄顯示取代後的指令：\(shown)")

    print("\n== 6. 取代失敗、確認")
    var e = await perform(m, [again(.prefix, "ls", sub: ("zzz", "y"))])
    check(e?.command == "!ls:s/zzz/y" && e?.exitCode == 1 && e?.output.contains("substitution failed") == true, "找不到要取代的文字：\(e?.output ?? "nil")")
    _ = await perform(m, [text("abc"), grep("b")])
    e = await perform(m, [again(.last, sub: ("grep", "sed"))])
    check(e?.exitCode == 1 && e?.output.contains("無法在拼塊裡套用") == true && m.log.count >= 2, "拼塊裡做不到：\(e?.output ?? "nil")")
    m.blocks = [ren("today", "x", ["today"], n: true)]; m.run(); await waitFor(10) { !m.isRunning }
    check(m.pendingConfirmation == nil && (m.log.last?.output ?? "").contains("today"), "只預覽：直接執行")
    m.blocks = [edit("today", "Mon", "Tue")]; m.run(); await waitFor(10) { !m.isPreparing }
    check(m.pendingConfirmation == "sed -i s/Mon/Tue/ today", "修改檔案內容：先確認")
    m.cancelConfirmation()
    let kept = try await conn.runCollecting("cat today").stdout
    check(kept == "Monday\n", "取消：檔案沒有改")
    check(try await conn.runCollecting(chapter21.teardown).exitCode == 0, "清理")

    m.blocks = []; m.add(.editFile); m.add(.search); check(m.blocks.map(\.kind) == [.editFile], "修改檔案內容後面不能接過濾")
}

try await run()
exit(failures == 0 ? 0 : 1)
