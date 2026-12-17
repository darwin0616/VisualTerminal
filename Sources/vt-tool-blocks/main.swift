// 驗收 inkling 寫的第 20 章拼塊：find、locate、updatedb、gzip／bzip2、date、cal
// （App/VisualTerminal 的 Block*.swift、Pipeline.swift、WorkspaceModel.swift、WorkspaceTabs.swift 符號連結）：
// 1. 用拼塊重組 linuxfun 第 20 章 10 題，逐字比對，並在測試伺服器上執行、套用同一套檢查
// 2. 課本 20.1～20.10 的例子（實際執行）、每一種選項的指令、不完整或危險的設定、分類
// 3. 用 App 的 WorkspaceModel 做完 10 題，以及 find 動作的確認：先列出檔案、取消、逐一詢問、不會蓋成同一個檔案
import AppKit
import Foundation
import VisualTerminalCore
import VisualTerminalExercises

var failures = 0, total = 0
@MainActor func check(_ ok: Bool, _ name: String) { total += 1; print(ok ? "✅" : "❌", name); if !ok { failures += 1 } }
@MainActor func same(_ got: String?, _ want: String?, _ name: String) { check(got == want, name + (got == want ? "：\(want ?? "nil")" : "：\(got ?? "nil")（應為 \(want ?? "nil")）")) }
func b(_ k: BlockKind, _ f: (inout Block) -> Void = { _ in }) -> Block { var x = Block(kind: k); f(&x); return x }
func day(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date { Calendar(identifier: .gregorian).date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))! }
func find(_ path: String = "", _ name: String = "", _ type: FindType = .any, _ f: (inout Block) -> Void = { _ in }) -> Block {
    b(.findFiles) { $0.paths = [path]; $0.text = name; $0.findType = type; f(&$0) }
}
func act(_ a: FindAction, _ to: String = "", ask: Bool = false) -> (inout Block) -> Void { { $0.findAction = a; $0.path = to; $0.askEach = ask } }
func save(_ p: String) -> Block { b(.saveToFile) { $0.path = p } }
func read(_ p: String, _ m: ReadMode = .all) -> Block { b(.readFile) { $0.paths = [p]; $0.readMode = m } }
func touch(_ p: String, _ t: Date? = nil) -> Block { b(.touchFile) { $0.paths = [p]; if let t { $0.setTime = true; $0.time = t } } }
func ls(_ p: String) -> Block { b(.listDirectory) { $0.paths = [p] } }
func cal(_ m: CalendarMode, _ y: Int = 1752, _ mo: Int = 9) -> Block { b(.calendar) { $0.calendarMode = m; $0.calendarYear = y; $0.calendarMonth = mo } }
func date(_ m: DateMode, _ t: String = "") -> Block { b(.showDate) { $0.dateMode = m; $0.text = t } }
func locate(_ t: String, _ db: String = "") -> Block { b(.locateFiles) { $0.text = t; $0.indexFile = db } }
func zip(_ k: BlockKind, _ t: CompressTool, _ p: String, keep: Bool = false) -> Block { b(k) { $0.compressTool = t; $0.paths = [p]; $0.keepOriginal = keep } }
let quiet = b(.errorOutput), count = b(.countLines)

let chapter20Blocks: [String: [[Block]]] = [
    "1": [[find("data", "*.txt")], [find("data", "*.txt") { $0.expandPattern = true }], [touch("b.txt")], [find("data", "*.txt") { $0.expandPattern = true }]],
    "2": [[find("data", "*.odf"), save("data_odf.txt")], [read("data_odf.txt")], [find("data/*.odf"), save("data_odf.txt")], [read("data_odf.txt")]],
    "3": [[find("data", "", .file) { $0.findTimeMode = .dates; $0.startTime = day(2010, 1, 30, 23, 59) }]],
    "4": [[touch("data/marker_start", day(2009, 8, 31, 23, 59))], [touch("data/marker_end", day(2009, 10, 1))],
          [find("data", "*.odf", .file) { $0.findTimeMode = .files; $0.newerFile = "data/marker_start"; $0.olderFile = "data/marker_end" }],
          [find("data", "*.odf", .file) { $0.findTimeMode = .dates; $0.startTime = day(2009, 8, 31, 23, 59); $0.useEnd = true; $0.endTime = day(2009, 10, 1) }]],
    "5": [[find("/etc", "*.conf", .file), quiet, count]],
    "6": [[b(.copy) { $0.paths = ["data/*.odf"]; $0.path = "backup/"; $0.recursive = true }], [ls("backup")], [find("data", "*.odf", .file, act(.copy, "backup/"))], [ls("backup")]],
    "7": [[touch("loctest.txt")], [locate("loctest.txt")], [b(.updateIndex) { $0.indexFile = "loctest.db" }], [locate("loctest.txt", "loctest.db")]],
    "8": [[find("", "*.htm")], [find("", "*.htm", .any, act(.move, "{}l"))], [find("", "*.htm*")]],
    "9": [[date(.full)], [date(.ymd)]],
    "10": [[cal(.current)], [cal(.year, 1582)], [cal(.year)], [cal(.month)]],
]
let mayFail: Set<String> = ["1-3", "7-1"]

func step(_ label: String, _ i: Int, _ p: [Block]) -> ExerciseStep? {
    pipelineRunCommand(p).map { mayFail.contains("\(label)-\(i)") ? .mayFail(.run($0)) : .run($0) }
}
func steps(_ label: String) -> [ExerciseStep] { (chapter20Blocks[label] ?? []).enumerated().compactMap { step(label, $0.offset, $0.element) } }
func connect() async throws -> SSHConnection {
    try await SSHConnection.connect(host: "127.0.0.1", port: 2222, username: "tester", password: "tester") { _ in true }
}
func kinds(_ m: [Block]) -> [BlockKind] { m.map(\.kind) }

@MainActor func run() async throws {
    print("== 1. 第 20 章：拼塊組出的操作和題目逐字相同")
    var derived: [Exercise] = []
    for ex in chapter20.exercises {
        let s = steps(ex.label), got = s.map(\.description), want = ex.steps.map(\.description)
        check(got == want, "第 \(ex.label) 題：\(got.joined(separator: "　"))" + (got == want ? "" : "（應為 \(want)）"))
        derived.append(Exercise(ex.label, ex.question, zh: ex.questionZh, book: ex.bookSolution, steps: s, note: ex.note, check: ex.check))
    }

    print("\n== 2. 第 20 章：在測試伺服器上用拼塊的操作做練習")
    let conn = try await connect()
    for r in try await runChapter(Chapter(number: 20, title: chapter20.title, setup: chapter20.setup, teardown: chapter20.teardown, exercises: derived), on: conn) {
        check(r.passed, "第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
    }

    print("\n== 3. 指令與課本的例子")
    same(find().command, "find .", "什麼都不填"); same(find("/etc").command, "find /etc", "20.1"); same(find("~/a b").command, "find ~/'a b'", "起點有空白")
    same(b(.findFiles) { $0.paths = ["/etc", "-x", " "] }.command, "find /etc ./-x", "多個起點、- 開頭")
    same(find("data/*") { $0.expandWildcards = false }.command, "find 'data/*'", "起點不展開")
    same(find("/data", "*.bak", .directory).command, "find /data -type d -name '*.bak'", "目錄"); same(find("", "a", .link).command, "find . -type l -name a", "連結")
    same(find("", "*.C") { $0.ignoreCase = true }.command, "find . -iname '*.C'", "-iname")
    same(find("") { $0.findTimeMode = .files; $0.newerFile = "file42.txt" }.command, "find . -newer file42.txt", "-newer")
    same(find("") { $0.findTimeMode = .files; $0.olderFile = "a b" }.command, "find . ! -newer 'a b'", "! -newer")
    same(find("") { $0.findTimeMode = .dates; $0.useStart = false; $0.useEnd = true; $0.endTime = day(2010, 1, 2, 3, 4) }.command, "find . ! -newermt '2010-01-02 03:04'", "只有不晚於")
    same(find("/data", "*.odf", .any, act(.copy, "/backup/")).command, "find /data -name '*.odf' -exec cp {} /backup/ \\;", "20.1 -exec cp")
    same(find("/data", "*.odf", .any, act(.remove, ask: true)).command, "find /data -name '*.odf' -ok rm {} \\;", "20.1 -ok rm")
    for (to, want) in [("backup", "backup/"), ("~", "~/"), ("~/b c", "~/'b c/'"), ("-x", "./-x/"), ("..", "../"), ("{}.old", "{}.old"), ("{} x", "'{} x'"), ("$(id)", "'$(id)/'")] {
        same(find("", "", .any, act(.move, to)).command, "find . -exec mv {} \(want) \\;", "目的地 \(to)")
    }
    same(find("", "*.htm", .file, act(.move, "{}l")).findListCommand, "find . -type f -name '*.htm' -print0", "先列出的指令")
    same(find("", "*.htm").findListCommand, nil, "只列出：沒有先列出的指令"); same(find("", "a", .any, act(.copy)).findListCommand, nil, "沒填完：沒有先列出的指令")
    same(locate("Samba").command, "locate -- Samba", "20.2 locate"); same(b(.locateFiles) { $0.text = "a b"; $0.ignoreCase = true; $0.indexFile = "~/x.db" }.command, "locate -i -d ~/x.db -- 'a b'", "locate 選項")
    same(b(.updateIndex).command, "updatedb", "updatedb"); same(b(.updateIndex) { $0.indexFile = "x.db"; $0.source = "/etc" }.command, "updatedb -l 0 -o x.db -U /etc", "updatedb 自己的索引")
    same(date(.custom, "%A %d-%m-%Y").command, "date '+%A %d-%m-%Y'", "20.3 date"); same(date(.seconds).command, "date +%s", "date +%s")
    same(date(.convert).command, "date -d @2000000000", "2000000000 秒"); same(cal(.month, 1970, 2).command, "cal 2 1970", "20.4 cal")
    same(b(.decompress) { $0.paths = ["a b.gz", "-c.gz"] }.command, "gunzip -- 'a b.gz' -c.gz", "gunzip"); same(zip(.compress, .bzip2, "*.txt", keep: true).command, "bzip2 -k *.txt", "bzip2 -k")
    let until = try await conn.runCollecting("TZ=Europe/Brussels " + (date(.convert).command ?? "")).stdout
    check(until.contains("May 18") && until.contains("05:33:20") && until.contains("2033"), "20.3 20 億秒：\(until.trimmingCharacters(in: .newlines))")
    for (tool, ext, cat) in [(CompressTool.gzip, "gz", ReadMode.gzip), (.bzip2, "bz2", .bzip2)] {
        _ = try await conn.runCollecting("mkdir -p vt20 && seq 1 5000 > vt20/text.txt")
        let z = try await conn.runCollecting((pipelineRunCommand([zip(.compress, tool, "vt20/text.txt")]) ?? "false") + " && ls vt20").stdout
        check(z == "text.txt.\(ext)\n", "\(tool) 壓縮後換成 .\(ext)：\(z.debugDescription)")
        let head = try await conn.runCollecting(pipelineRunCommand([read("vt20/text.txt.\(ext)", cat), b(.head) { $0.count = 2 }]) ?? "false").stdout
        check(head == "1\n2\n", "直接看壓縮檔 \(cat)：\(head.debugDescription)")
        let back = try await conn.runCollecting((pipelineRunCommand([zip(.decompress, tool, "vt20/*.\(ext)", keep: true)]) ?? "false") + " && ls vt20 && wc -l < vt20/text.txt; rm -r vt20").stdout
        check(back == "text.txt\ntext.txt.\(ext)\n5000\n", "解壓縮並保留（萬用字元）：\(back.debugDescription)")
    }

    print("\n== 4. 不完整的設定與分類")
    for (name, x) in [("日期都關掉", find("") { $0.findTimeMode = .dates; $0.useStart = false }), ("比較檔案沒填", find("") { $0.findTimeMode = .files }), ("複製沒填目的地", find("", "", .any, act(.copy, " "))),
                      ("locate 沒填", locate(" ")), ("壓縮沒填", b(.compress)), ("格式沒填", date(.custom)), ("格式換行", date(.custom, "a\nb")), ("秒數不是數字", b(.showDate) { $0.dateMode = .convert; $0.unixSeconds = "1;id" }),
                      ("13 月", cal(.month, 2026, 13)), ("0 年", cal(.year, 0))] { same(x.command, nil, "不能執行：\(name)") }
    let k = Array(BlockKind.allCases.prefix(60)), new = Array(k.suffix(7))
    check(k.count == 60 && new == [.findFiles, .locateFiles, .updateIndex, .compress, .decompress, .showDate, .calendar], "共 60 種，新的 7 種在最後")
    check(new.map(\.category) == [.file, .file, .file, .file, .file, .source, .source] && new.allSatisfy { $0.isSource && !$0.isSink && !$0.isAlone && !$0.isSession } && new.map(\.isWrite) == [false, false, true, true, true, false, false], "分類與性質")
    check(new.map(\.title) == ["尋找檔案（find）", "快速尋找（locate）", "建立索引（updatedb）", "壓縮", "解壓縮", "日期時間（date）", "月曆（cal）"], "名稱")
    check(new.allSatisfy { !$0.summary.isEmpty && NSImage(systemSymbolName: $0.symbol, accessibilityDescription: nil) != nil }, "說明與圖示")
    check(!b(.findFiles).ignoreCase && !b(.locateFiles).ignoreCase && b(.search).ignoreCase, "預設分大小寫（搜尋維持原本的預設）")
    let del = find("", "a", .any, act(.remove)), ask = find("", "a", .any, act(.remove, ask: true)), list = find("", "a")
    check(pipelineIsWrite([del]) && pipelineIsDestructive([del]) && !pipelineIsWrite([list]) && !pipelineIsDestructive([find("", "a", .any, act(.move, "b"))]), "寫入與刪除的判斷")
    check(pipelineAcceptsInput([ask]) && !pipelineAcceptsInput([del]) && !pipelineAcceptsInput([list]), "只有逐一詢問要接受輸入")
    check(pipelineCommand([ask, quiet]) == nil && pipelineCommand([del, quiet]) == "find . -name a -exec rm {} \\; 2> /dev/null", "逐一詢問不能接錯誤訊息")
    check(pipelineIsWrite([date(.full), b(.thenAlways), del]) && pipelineIsDestructive([date(.full), b(.thenAlways), del]), "一行多個指令也會確認")

    try await workspace(conn)
    await conn.close()
    print(failures == 0 ? "\n全部通過（\(total) 項）" : "\n失敗 \(failures)/\(total) 項")
}

@MainActor func waitFor(_ seconds: Double, _ cond: () -> Bool) async {
    for _ in 0..<Int(seconds * 20) where !cond() { try? await Task.sleep(for: .milliseconds(50)) }
}
@MainActor func ask(_ m: WorkspaceModel, _ line: [Block]) async {
    m.blocks = line; m.run(); await waitFor(10) { !m.isPreparing }
}
@MainActor func perform(_ m: WorkspaceModel, _ line: [Block]) async -> (output: String, code: Int32?)? {
    let before = m.log.count
    await ask(m, line)
    if pipelineIsWrite(line) != (m.pendingConfirmation != nil) { print("   確認不對：\(m.pendingConfirmation ?? "nil")"); return nil }
    m.confirmRun()
    await waitFor(20) { !m.isRunning }
    guard m.log.count == before + 1, let e = m.log.last, !e.running, e.command == pipelineDisplay(line) else { print("   紀錄 \(before) → \(m.log.count)"); return nil }
    return (e.output, e.exitCode)
}

@MainActor func workspace(_ conn: SSHConnection) async throws {
    print("\n== 5. 用工作區做完第 20 章")
    let tabs = WorkspaceTabs(connection: conn)
    await tabs.startFirst()
    let m = tabs.selected
    guard let shell = m.shell else { check(false, "startFirst()：\(m.startError ?? "")"); return }
    check(try await conn.runCollecting(chapter20.setup).exitCode == 0, "建立練習檔")
    for ex in chapter20.exercises {
        var results: [StepResult] = []
        for (i, p) in chapter20Blocks[ex.label]!.enumerated() {
            if let r = await perform(m, p) { results.append(StepResult(step: step(ex.label, i, p)!, output: r.output, exitCode: r.code)) }
        }
        var problems = results.count == ex.steps.count ? [] : ["少了 \(ex.steps.count - results.count) 個結果"]
        if problems.isEmpty { problems = try await ex.check(ExerciseContext(session: shell, results: results)) }
        check(problems.isEmpty, "第 \(ex.label) 題" + (problems.isEmpty ? "" : "：\(problems)"))
    }
    check(try await conn.runCollecting(chapter20.teardown).exitCode == 0, "清理")

    print("\n== 6. find 動作的確認")
    _ = try await conn.runCollecting("mkdir vt20 && touch vt20/1.odf 'vt20/2 x.odf' vt20/3.odf vt20/keep.txt")
    func left() async throws -> String { try await conn.runCollecting("ls vt20").stdout }
    let all = "1.odf\n2 x.odf\n3.odf\nkeep.txt\n"
    await ask(m, [find("vt20", "*.odf", .file, act(.remove))])
    let d = m.pendingDetails ?? ""
    check(m.pendingIsDestructive && d.hasPrefix("符合的檔案（3 個）") && ["vt20/1.odf", "vt20/2 x.odf", "vt20/3.odf"].allSatisfy(d.contains) && !d.contains("keep"), "刪除前列出 3 個檔案：\(d.debugDescription)")
    m.cancelConfirmation()
    check(try await left() == all, "取消：檔案都還在")
    await ask(m, [find("vt20", "*.zip", .file, act(.remove))]); check(m.pendingDetails == "沒有符合的檔案。", "沒有符合：\(m.pendingDetails ?? "nil")"); m.cancelConfirmation()
    await ask(m, [find("vt20/nope", "", .any, act(.remove))]); check(m.pendingDetails?.hasPrefix("無法列出") == true, "起點不存在：\(m.pendingDetails ?? "nil")"); m.cancelConfirmation()
    await ask(m, [date(.full), b(.thenAlways), find("vt20", "*.odf", .file, act(.remove))]); check(m.pendingDetails == "這一行有多個指令，無法先列出符合的檔案。" && m.pendingIsDestructive, "一行多個指令：\(m.pendingDetails ?? "nil")"); m.cancelConfirmation()
    let moved = await perform(m, [find("vt20", "*.odf", .file, act(.move, "vt20/none"))])
    check(try await left() == all && moved?.output.isEmpty == false, "移到不存在的目錄：失敗，檔案沒有蓋成同一個")
    let logged = m.log.count
    await ask(m, [find("vt20", "[12]*.odf", .file, act(.remove, ask: true))]); m.confirmRun()
    await waitFor(5) { (m.log.last?.output ?? "").contains("?") }
    check(m.log.count == logged + 1 && m.acceptsInput && m.isRunning, "逐一詢問：\((m.log.last?.output ?? "").debugDescription)")
    m.sendInput("y"); try await Task.sleep(for: .milliseconds(500)); m.sendInput("n")
    await waitFor(5) { !m.isRunning }
    let after = try await left().split(separator: "\n")
    check(!m.isRunning && after.count == 3 && after.contains("3.odf"), "回答 y、n：只刪除一個（\(after)）")
    if m.isRunning { m.stop() }
    _ = try await conn.runCollecting("rm -r vt20")

    func expectKinds(_ want: [BlockKind], _ name: String) { check(kinds(m.blocks) == want, "\(name)\(kinds(m.blocks) == want ? "" : "：\(kinds(m.blocks))")") }
    m.blocks = []; m.add(.findFiles); m.add(.errorOutput); m.add(.countLines); m.add(.saveToFile); expectKinds([.findFiles, .errorOutput, .countLines, .saveToFile], "依序接在後面")
    m.blocks = []; m.add(.showDate); m.add(.embed); m.add(.text); expectKinds([.showDate, .embed, .text], "日期可以內嵌")
    m.blocks = []; m.add(.compress); m.add(.sort); expectKinds([.compress], "壓縮後面不能接過濾")
}

try await run()
exit(failures == 0 ? 0 : 1)
