// 驗收 inkling 寫的第 17 章功能：萬用字元的開關、展開檔名（echo *）、確認之前列出符合的檔案
// （App/VisualTerminal 的 Block*.swift、Pipeline.swift、WorkspaceModel.swift、WorkspaceTabs.swift 符號連結）：
// 1. 用拼塊重組 linuxfun 第 17 章 17 題，逐字比對，並在測試伺服器上執行、套用同一套檢查
// 2. 各拼塊展開／不展開的寫法、輸入文字、確認畫面的文字
// 3. 用 App 的 WorkspaceTabs／WorkspaceModel 做完第 17 章，以及刪除、搬移、複製、改名前列出的檔案
import Foundation
import VisualTerminalCore
import VisualTerminalExercises

var failures = 0, total = 0
@MainActor func check(_ ok: Bool, _ name: String) { total += 1; print(ok ? "✅" : "❌", name); if !ok { failures += 1 } }
@MainActor func same(_ got: String?, _ want: String?, _ name: String) { check(got == want, name + (got == want ? "：\(want ?? "nil")" : "：\(got ?? "nil")（應為 \(want ?? "nil")）")) }
func b(_ k: BlockKind, _ f: (inout Block) -> Void = { _ in }) -> Block { var x = Block(kind: k); f(&x); return x }
func ls(_ p: String...) -> Block { b(.listDirectory) { $0.paths = p } }
func touch(_ p: String...) -> Block { b(.touchFile) { $0.paths = p } }
func rm(_ p: String...) -> Block { b(.remove) { $0.paths = p } }
func cd(_ p: String) -> Block { b(.changeDirectory) { $0.target = .path; $0.path = p } }
func mkdir(_ p: String) -> Block { b(.makeDirectory) { $0.path = p } }
func text(_ t: String, files: Bool = false, vars: Bool = false) -> Block { b(.text) { $0.text = t; $0.expandFiles = files; $0.expandVariables = vars } }
func set(_ n: String, _ v: String, expand: Bool = false) -> Block { b(.variable) { $0.variableName = n; $0.variableValue = v; $0.expandVariables = expand } }
func plain(_ x: Block) -> Block { var y = x; y.expandWildcards = false; return y }
var then: Block { b(.thenAlways) }

let chapter17Blocks: [String: [[Block]]] = [
    "1": [[mkdir("testdir"), then, cd("testdir")]],
    "2": [[touch("file1", "file10", "file11", "file2", "File2", "File3")], [touch("file33", "fileAB", "filea", "fileA", "fileAAA")],
          [touch("file(")], [touch("file 2")]],
    "3": [[ls("file*")]], "4": [[ls("File*")]], "5": [[ls("file*[0-9]")]], "6": [[ls("file*[a-zA-Z]")]],
    "7": [[ls("File[0-9]*")]], "8": [[ls("File[0-9]")]], "9": [[ls("[a-zA-Z]*[0-9]")]], "10": [[ls("?????")]],
    "11": [[ls("[fF]*[3A]")]], "12": [[ls("f[iR]*[0-9]")]], "13": [[ls("[!F]*")]],
    "14": [[set("LANG", "C.UTF-8")], [set("MyLANG", "$LANG", expand: true)], [text("$MyLANG", vars: true)]],
    "15": [[ls("[A-Z]*")], [ls("[a-z]*")], [set("LANG", "C")], [ls("[A-Z]*")], [ls("[a-z]*")]],
    "16": [[text("*", files: true)]],
    "17": [[b(.directoryStack) { $0.stackAction = .push; $0.path = "/etc" }], [b(.directoryStack) { $0.stackAction = .pop }]],
]

func step(from blocks: [Block]) -> ExerciseStep? {
    switch pipelineAction(blocks) {
    case .cd(let t)?: return .cd(t)
    case .pushd(let p)?: return .pushd(p)
    case .popd?: return .popd
    default: break
    }
    guard let c = pipelineRunCommand(blocks) else { return nil }
    let names = pipelineVariableNames(blocks)
    return !names.isEmpty ? .variables(c, names: names) : pipelineIsLine(blocks) ? .line(c) : .run(c)
}
func connect() async throws -> SSHConnection {
    try await SSHConnection.connect(host: "127.0.0.1", port: 2222, username: "tester", password: "tester") { _ in true }
}

@MainActor func run() async throws {
    print("== 1. 第 17 章：拼塊組出的操作和題目逐字相同")
    var derived: [Exercise] = []
    for ex in chapter17.exercises {
        let ops = chapter17Blocks[ex.label] ?? [], steps = ops.compactMap(step(from:))
        let got = steps.map(\.description), want = ex.steps.map(\.description)
        check(got == want && ops.compactMap(pipelineDisplay) == want, "第 \(ex.label) 題：\(got.joined(separator: "　"))" + (got == want ? "" : "（應為 \(want)）"))
        derived.append(Exercise(ex.label, ex.question, zh: ex.questionZh, book: ex.bookSolution, steps: steps, note: ex.note, check: ex.check))
    }

    print("\n== 2. 第 17 章：在測試伺服器上用拼塊的操作做練習")
    let conn = try await connect()
    for r in try await runChapter(Chapter(number: 17, title: chapter17.title, setup: chapter17.setup, teardown: chapter17.teardown, exercises: derived), on: conn) {
        check(r.passed, "第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
    }

    print("\n== 3. 展開與不展開")
    func block(_ k: BlockKind) -> Block { b(k) { $0.paths = ["~/a b*", "[0-9]?"]; $0.path = "d[1]"; $0.text = "x" } }
    let on = "~/'a b'* [0-9]?", off = "~/'a b*' '[0-9]?'"
    for (k, head, tail) in [(BlockKind.readFile, "cat", ""), (.listDirectory, "ls", ""), (.fileType, "file", ""), (.copy, "cp", " 'd[1]'"),
                            (.move, "mv", " 'd[1]'"), (.remove, "rm", ""), (.rename, "rename 's/x$//'", ""), (.byteDump, "od", "")] {
        same(block(k).command, "\(head) \(on)\(tail)", "\(k.title) 展開")
        same(plain(block(k)).command, "\(head) \(off)\(tail)", "\(k.title) 不展開")
        check(block(k).usesWildcards && block(k).hasWildcardPath && plain(block(k)).hasWildcardPath && !b(k) { $0.paths = ["a[", ""] }.hasWildcardPath, "\(k.title)：hasWildcardPath")
    }
    same(touch("a*").command, "touch 'a*'", "建立空檔案：不展開")
    check(BlockKind.allCases.filter { Block(kind: $0).usesWildcards }.count == 14 && !touch("a*").hasWildcardPath, "只有 14 種拼塊可以用萬用字元（第 20 章加了 find、壓縮、解壓縮，第 21 章加了修改檔案內容，第 23 章加了變更權限，第 25 章加了 script 的參數）")
    check(Block(kind: .remove).expandWildcards && !Block(kind: .text).expandFiles, "預設值")
    same(rm("[", "a[b").command, "rm '[' 'a[b'", "不完整的 [：一般字元")
    same(ls("-*").command, "ls -- -*", "- 開頭")

    same(text("file* $USER  $(id)", files: true).command, "echo file* '$USER' '$(id)'", "展開檔名：其他照原樣")
    same(text("*\n*.txt", files: true).command, "echo * *.txt", "展開檔名：多行變成一行")
    check(text("a*\nb", files: true).heredocTrailer == nil && text("a*\nb").heredocTrailer != nil, "展開檔名不用 here document")
    same(text("*").command, "echo '*'", "沒有開啟：* 加引號")
    same(b(.text) { $0.text = "*"; $0.expandFiles = true; $0.useBinEcho = true; $0.noNewline = true }.command, "/bin/echo -n *", "和其他選項一起用")
    same(text("  ", files: true).command.map { $0.trimmingCharacters(in: .whitespaces) }, "echo", "只有空白")
    same(pipelineCommand([text("*", files: true), b(.saveToFile) { $0.path = "list.txt" }]), "echo * > list.txt", "展開檔名＋存到檔案")
    same(pipelineCommand([b(.currentDirectory), b(.embed), ls("a*")]), "ls a* $(pwd)", "內嵌＋萬用字元")

    print("\n== 4. 確認畫面的文字")
    same(matchedFilesSummary([]), "沒有符合的檔案。", "沒有")
    same(matchedFilesSummary(["a", "b\nc"]), "符合的檔案（2 個）：\na\nb⏎c", "檔名有換行")
    let ten = (1...10).map { "f\($0)" }
    check(!matchedFilesSummary(ten).contains("還有") && matchedFilesSummary(ten).hasSuffix("\nf10"), "剛好 10 個")
    check(matchedFilesSummary(ten + ["x", "-rf"]).hasSuffix("f10\n…還有 2 個\n注意：有檔名以 - 開頭，會被當成選項。"), "超過 10 個、- 開頭")
    check(pipelineMatchPaths([rm("a*", " b ")]) == ["a*", "b"] && pipelineMatchPaths([rm("a")]) == nil && pipelineMatchPaths([plain(rm("a*"))]) == nil && pipelineMatchPaths([ls("a*")]) == nil, "pipelineMatchPaths")
    check(pipelineNeedsMatches([cd("x"), then, rm("a*")]) && pipelineMatchPaths([cd("x"), then, rm("a*")]) == nil, "一行多個指令：不先列出")
    check(pipelineMatchPaths([rm("a*"), b(.background)]) == ["a*"], "背景執行")

    try await workspace(conn)
    await conn.close()
    print(failures == 0 ? "\n全部通過（\(total) 項）" : "\n失敗 \(failures)/\(total) 項")
}

@MainActor func waitFor(_ seconds: Double, _ cond: () -> Bool) async {
    for _ in 0..<Int(seconds * 50) where !cond() { try? await Task.sleep(for: .milliseconds(20)) }
}

/// 按「執行」，等到跳出確認或開始執行；回傳確認畫面的檔案清單
@MainActor func ask(_ m: WorkspaceModel, _ line: [Block]) async -> String? {
    m.blocks = line
    guard m.canRun else { print("   canRun 是 false：\(pipelineDisplay(line) ?? "nil")"); return nil }
    m.run()
    await waitFor(10) { !m.isPreparing }
    return m.pendingDetails
}

@MainActor func perform(_ m: WorkspaceModel, _ line: [Block]) async -> StepResult? {
    let before = m.log.count
    _ = await ask(m, line)
    m.confirmRun()
    await waitFor(20) { !m.isRunning }
    guard m.log.count == before + 1, let e = m.log.last, !e.running else { print("   紀錄 \(before) → \(m.log.count)"); return nil }
    return StepResult(step: step(from: line) ?? .popd, output: e.output, exitCode: e.exitCode, cwdAfter: m.shell?.cwd ?? "")
}

@MainActor func workspace(_ conn: SSHConnection) async throws {
    print("\n== 5. WorkspaceTabs：用工作區做完第 17 章")
    let tabs = WorkspaceTabs(connection: conn)
    await tabs.startFirst()
    let m = tabs.selected
    guard let shell = m.shell else { check(false, "startFirst()：\(m.startError ?? "")"); return }
    check(try await conn.runCollecting(chapter17.setup).exitCode == 0, "開始前沒有 testdir")
    for ex in chapter17.exercises {
        var results: [StepResult] = []
        for line in chapter17Blocks[ex.label]! { if let r = await perform(m, line) { results.append(r) } }
        var problems = results.count == ex.steps.count ? [] : ["少了 \(ex.steps.count - results.count) 個結果"]
        if problems.isEmpty { problems = try await ex.check(ExerciseContext(session: shell, results: results)) }
        check(problems.isEmpty, "第 \(ex.label) 題" + (problems.isEmpty ? "" : "：\(problems)"))
    }

    print("\n== 6. 確認之前列出符合的檔案（在 ~/testdir）")
    func files() async throws -> Set<String> { Set(try await conn.runCollecting("ls -A ~/testdir").stdout.split(separator: "\n").map(String.init)) }
    let all = try await files(), count = m.log.count
    m.blocks = [rm("File*")]; m.run()
    check(m.isPreparing && !m.canRun && m.pendingConfirmation == nil, "先查詢，還沒跳出確認，也不能再按執行")
    await waitFor(10) { !m.isPreparing }
    check(m.pendingConfirmation == "rm File*" && m.pendingDetails == "符合的檔案（2 個）：\nFile2\nFile3" && m.pendingIsDestructive, "刪除：\(m.pendingDetails ?? "nil")")
    m.cancelConfirmation()
    let after = try await files()
    check(after == all && m.log.count == count && m.pendingDetails == nil && m.canRun, "取消：檔案都在、沒有紀錄")
    _ = await perform(m, [rm("File*")])
    let removed = try await files()
    check(removed == all.subtracting(["File2", "File3"]) && m.pendingDetails == nil, "確認：刪除的和列出的相同")
    check(await ask(m, [rm("File*")]) == "沒有符合的檔案。", "沒有符合的檔案"); m.cancelConfirmation()
    check(await ask(m, [rm("file*")])?.contains("（11 個）") == true && m.pendingDetails?.hasSuffix("…還有 1 個") == true, "超過 10 個"); m.cancelConfirmation()
    check(await ask(m, [rm("file1")]) == nil && m.pendingConfirmation == "rm file1", "沒有萬用字元：直接確認"); m.cancelConfirmation()
    check(await ask(m, [plain(rm("file*"))]) == nil && m.pendingConfirmation == "rm 'file*'", "不展開：直接確認"); m.cancelConfirmation()
    check(await ask(m, [cd("/tmp"), then, rm("file*")])?.hasPrefix("這一行有多個指令") == true && m.pendingConfirmation == "cd /tmp ; rm file*", "一行多個指令"); m.cancelConfirmation()

    _ = await perform(m, [mkdir("sub")])
    check(await ask(m, [b(.copy) { $0.paths = ["file1?"]; $0.path = "sub" }]) == "符合的檔案（2 個）：\nfile10\nfile11", "複製"); m.cancelConfirmation()
    check(await ask(m, [b(.move) { $0.paths = ["file1?"]; $0.path = "sub" }]) == "符合的檔案（2 個）：\nfile10\nfile11", "搬移")
    m.confirmRun(); await waitFor(5) { !m.isRunning }
    let moved = try await conn.runCollecting("ls ~/testdir/sub").stdout
    check(moved == "file10\nfile11\n", "搬移後在 sub")
    check(await ask(m, [b(.remove) { $0.paths = ["s*"]; $0.recursive = true }]) == "符合的檔案（1 個）：\nsub/", "目錄的最後有 /")
    m.confirmRun(); await waitFor(5) { !m.isRunning }
    check(await ask(m, [b(.rename) { $0.text = "AB"; $0.replacement = "_ab"; $0.paths = ["*A[B]"] }]) == "符合的檔案（1 個）：\nfileAB", "批次改名")
    m.confirmRun(); await waitFor(5) { !m.isRunning }
    let renamed = try await files(); check(renamed.contains("file_ab") && !renamed.contains("fileAB"), "改名成功")

    m.blocks = [rm("file*")]; m.run(); m.blocks = [ls("")]
    await waitFor(10) { !m.isPreparing }
    check(m.pendingConfirmation == nil && m.pendingDetails == nil && m.canRun, "查詢時改了拼塊：不確認舊的指令")
    _ = await perform(m, [touch("[x]")]); _ = await perform(m, [touch("x")])
    check(await ask(m, [rm("[x]")]) == "符合的檔案（1 個）：\nx", "[x] 展開時是 x，確認時看得到")
    m.cancelConfirmation()
    _ = await perform(m, [plain(rm("[x]"))])
    let left = try await files(); check(left.contains("x") && !left.contains("[x]"), "不展開：刪除檔名是 [x] 的檔案")
    m.blocks = [b(.historyRepeat) { $0.repeatMode = .prefix; $0.repeatText = "rm File" }]; m.run()
    await waitFor(10) { !m.isPreparing }
    check(m.pendingConfirmation == "rm File*" && m.pendingDetails == "沒有符合的檔案。", "重複執行：一樣先列出"); m.cancelConfirmation()
    let clean = try await conn.runCollecting("cd && " + chapter17.teardown + " && test ! -e testdir")
    check(clean.exitCode == 0, "清理")
}

try await run()
exit(failures == 0 ? 0 : 1)
