// 驗收 inkling 寫的檔案／文字拼塊與終端機分頁（App/VisualTerminal 的 Blocks.swift、WorkspaceModel.swift、WorkspaceTabs.swift 符號連結）：
// 1. 用拼塊重組 linuxfun 第 9、10 章 27 題，逐字比對指令，並在測試伺服器上執行、套用同一套檢查
// 2. 邊界情況與管線規則
// 3. 用 App 的 WorkspaceTabs／WorkspaceModel 做完兩章（第 10 章第 10 題用兩個分頁）
import Foundation
import VisualTerminalCore
import VisualTerminalExercises

var failures = 0, total = 0
@MainActor func check(_ ok: Bool, _ name: String) { total += 1; print(ok ? "✅" : "❌", name); if !ok { failures += 1 } }
@MainActor func same(_ got: String?, _ want: String?, _ name: String) {
    check(got == want, "\(name)：\(got.map { "`\($0)`" } ?? "nil")" + (got == want ? "" : "（應為 \(want.map { "`\($0)`" } ?? "nil")）"))
}
func b(_ k: BlockKind, _ f: (inout Block) -> Void = { _ in }) -> Block { var x = Block(kind: k); f(&x); return x }
func cd(_ p: String) -> [Block] { [b(.changeDirectory) { $0.target = .path; $0.path = p }] }
func mkdir(_ p: String) -> [Block] { [b(.makeDirectory) { $0.path = p }] }
func read(_ paths: [String], _ mode: ReadMode = .all, count: Int = 10) -> Block {
    b(.readFile) { $0.paths = paths; $0.readMode = mode; $0.count = count }
}
func save(_ p: String, append: Bool = false) -> Block { b(.saveToFile) { $0.path = p; $0.append = append } }
func text(_ t: String) -> Block { b(.text) { $0.text = t } }
func file(_ paths: [String]) -> [Block] { [b(.fileType) { $0.paths = paths }] }
func copy(_ src: [String], _ dst: String, r: Bool = false) -> [Block] { [b(.copy) { $0.paths = src; $0.path = dst; $0.recursive = r }] }
func move(_ src: [String], _ dst: String) -> [Block] { [b(.move) { $0.paths = src; $0.path = dst }] }

/// 第 9 章第 6 題：和核心相同的「昨天」時間
let yesterday: Date = {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyyMMddHHmm"
    return f.date(from: chapter09YesterdayStamp)!
}()

/// 一個操作：執行一條管線，或在「第二個分頁」開始／停止
enum Op { case run([Block]), start([Block]), stop }

let chapter09Blocks: [String: [Op]] = [
    "1": [.run([b(.listDirectory) { $0.paths = ["/bin"] }])],
    "2": [.run(file(["/bin/cat", "/etc/passwd", "/usr/bin/passwd"]))],
    "3a": [.run([b(.download) { $0.url = chapter09DownloadBase + "/studentfiles/wolf.jpg" }]),
           .run([b(.download) { $0.url = chapter09DownloadBase + "/books/LinuxFun.pdf" }])],
    "3b": [.run(file(["wolf.jpg", "LinuxFun.pdf"]))],
    "3c": [.run(move(["wolf.jpg"], "wolf.pdf"))],
    "3d": [.run(file(["wolf.pdf", "LinuxFun.pdf"]))],
    "4": [.run(mkdir("~/touched")), .run(cd("~/touched"))],
    "5": [.run([b(.touchFile) { $0.paths = ["today.txt", "yesterday.txt"] }])],
    "6": [.run([b(.touchFile) { $0.paths = ["yesterday.txt"]; $0.setTime = true; $0.time = yesterday }])],
    "7": [.run(copy(["yesterday.txt"], "copy.yesterday.txt"))],
    "8": [.run(move(["copy.yesterday.txt"], "kim"))],
    "9": [.run(mkdir("~/testbackup")), .run(copy(["~/touched/*"], "~/testbackup", r: true))],
    "10": [.run([b(.remove) { $0.paths = ["~/testbackup"]; $0.recursive = true; $0.force = true }])],
    "11": [.run(mkdir("~/etcbackup")), .run(copy(["/etc/*.conf"], "~/etcbackup"))],
    "12": [.run(cd("~/etcbackup")),
           .run([b(.rename) { $0.text = ".conf"; $0.replacement = ".backup"; $0.onlyAtEnd = true; $0.paths = ["*.conf"] }])],
]

let chapter10Blocks: [String: [Op]] = [
    "1": [.run([read(["/etc/services"], .head, count: 12)])],
    "2": [.run([read(["/etc/passwd"], .tail, count: 1)])],
    "3": [.run([text("One\nTwo\nThree\nFour\nFive\n"), save("count.txt")])],
    "4": [.run(copy(["count.txt"], "cnt.txt"))],
    "5": [.run([read(["count.txt"]), save("catcnt.txt")])],
    "6": [.run([read(["catcnt.txt"], .reverse)])],
    "7": [.run([read(["/etc/services"], .pager)])],
    "8": [.run([read(["/usr/bin/passwd"], .strings)])],
    "9": [.run([b(.listDirectory) { $0.paths = ["/etc"]; $0.longFormat = true; $0.reverse = true; $0.listSort = .size }])],
    "10": [.run([text("this is the first line"), save("tailing.txt")]),
           .start([read(["tailing.txt"], .follow)]),
           .run([text("This is another line"), save("tailing.txt", append: true)]),
           .stop],
    "11": [.run([read(["/etc/passwd"]), save("tailing.txt", append: true)])],
    "12": [.run(move(["tailing.txt"], "tmp.txt")), .run([read(["/etc/passwd", "tmp.txt"]), save("tailing.txt")])],
]

func step(from blocks: [Block]) -> ExerciseStep? {
    if let a = pipelineAction(blocks) {
        switch a {
        case .cd(let t): return .cd(t)
        case .pushd(let p): return .pushd(p)
        case .popd: return .popd
        default: return nil   // 別名、set -x（第 12 章，vt-shell-blocks 驗收）
        }
    }
    return pipelineCommand(blocks).map(ExerciseStep.run)
}

func step(from op: Op) -> ExerciseStep? {
    switch op {
    case .run(let p): return step(from: p)
    case .start(let p): return pipelineCommand(p).map(ExerciseStep.start)
    case .stop: return .stop
    }
}

@MainActor func verbatim(_ chapter: Chapter, _ map: [String: [Op]]) -> [Exercise] {
    var derived: [Exercise] = []
    for ex in chapter.exercises {
        guard let ops = map[ex.label] else { check(false, "第 \(ex.label) 題沒有拼塊對應"); continue }
        let steps = ops.compactMap(step(from:))
        let got = steps.map(\.description), want = ex.steps.map(\.description)
        let displays = ops.compactMap { op -> String? in
            if case .run(let p) = op { return pipelineDisplay(p) ?? "nil" }
            if case .start(let p) = op { return "［第二個終端機］" + (pipelineDisplay(p) ?? "nil") }
            return "［第二個終端機］Ctrl-C"
        }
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
    for (chapter, map) in [(chapter09, chapter09Blocks), (chapter10, chapter10Blocks)] {
        print("== 1. 第 \(chapter.number) 章：拼塊組出的操作和題目逐字相同")
        let derived = verbatim(chapter, map)
        print("\n== 2. 第 \(chapter.number) 章：在測試伺服器上用拼塊的操作做練習")
        let conn = try await connect()
        let ch = Chapter(number: chapter.number, title: chapter.title, setup: chapter.setup, teardown: chapter.teardown, exercises: derived)
        for r in try await runChapter(ch, on: conn) {
            check(r.passed, "第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
        }
        await conn.close()
        print("")
    }

    print("== 3. 指令組裝的邊界情況")
    same(read(["~/a b.log"]).command, "cat ~/'a b.log'", "讀取檔案（~ 與空白，和階段 02 相同）")
    same(read(["", " "]).command, nil, "讀取檔案沒填")
    same(read(["x"], .head, count: 0).command, nil, "前 0 行 → nil")
    same(read(["-x"]).command, "cat -- -x", "讀取檔案以 - 開頭加 --")
    same(read(["/var/log/*.log", " b "]).command, "cat /var/log/*.log b", "讀取檔案：萬用字元、去空白")
    same(read(["$(id)*"]).command, "cat '$(id)'*", "讀取檔案：惡意字串＋萬用字元")
    same(text("").command, nil, "輸入文字沒填")
    same(text("a b\n\n").command, "echo 'a b'", "一行文字去掉結尾換行")
    same(text("$(id) `x`").command, "echo '$(id) `x`'", "文字裡的 $() 不會執行")
    let multi = text("a\nEOF\n")
    same(multi.command, "cat <<'EOF1'", "多行文字：結束記號避開內容")
    same(multi.heredocTrailer, "\na\nEOF\nEOF1", "多行文字的 trailer")
    same(text("a").heredocTrailer, nil, "一行文字沒有 trailer")
    same(save("").command, nil, "存到檔案沒填")
    same(save("~/out dir/x.txt", append: true).command, ">> ~/'out dir/x.txt'", "附加、~ 與空白")
    same(b(.download) { $0.url = "localhost/x" }.command, nil, "下載：不是網址 → nil")
    same(b(.download) { $0.url = " http://x/y; id " }.command, "wget 'http://x/y; id'", "下載：惡意網址加引號")
    same(b(.download) { $0.url = "https://example.com/a.pdf" }.command, "wget https://example.com/a.pdf", "下載 https")
    same(b(.touchFile).command, nil, "touch 沒填")
    same(b(.touchFile) { $0.paths = ["-x", "my file"] }.command, "touch -- -x 'my file'", "touch 以 - 開頭、含空白")
    var comps = DateComponents(); comps.year = 2008; comps.month = 10; comps.day = 25; comps.hour = 14; comps.minute = 5
    same(b(.touchFile) { $0.paths = ["y.txt"]; $0.setTime = true; $0.time = Calendar.current.date(from: comps)! }.command,
         "touch -t 200810251405 y.txt", "touch -t（課本的例子）")
    same(copy(["a"], "").first?.command, nil, "複製沒填目的地")
    same(copy([""], "b").first?.command, nil, "複製沒填來源")
    same(copy(["a b"], "c d").first?.command, "cp 'a b' 'c d'", "複製含空白")
    same(copy(["-a"], "b").first?.command, "cp -- -a b", "複製：來源以 - 開頭")
    same(copy(["a"], "-b").first?.command, "cp -- a -b", "複製：目的地以 - 開頭")
    same(move(["a", "b"], "dir").first?.command, "mv a b dir", "搬移多個檔案")
    same(b(.remove) { $0.paths = ["x"]; $0.force = true }.command, "rm -f x", "rm -f")
    same(b(.remove) { $0.paths = ["x"]; $0.recursive = true }.command, "rm -r x", "rm -r")
    same(b(.remove) { $0.paths = ["*.tmp"] }.command, "rm *.tmp", "rm 萬用字元")
    same(b(.remove) { $0.paths = ["$(id)*"] }.command, "rm '$(id)'*", "rm 惡意字串")
    same(b(.remove).command, nil, "rm 沒填")
    same(b(.rename) { $0.paths = ["*"] }.command, nil, "批次改名沒填要找的文字")
    same(b(.rename) { $0.text = "a.b"; $0.replacement = "c/d$"; $0.onlyAtEnd = false; $0.paths = ["*"] }.command,
         "rename 's/a\\.b/c\\/d\\$/' *", "批次改名跳脫 regex 與取代字元")
    same(b(.rename) { $0.text = "x(1)"; $0.replacement = ""; $0.paths = ["x*"] }.command,
         "rename 's/x\\(1\\)$//' x*", "批次改名：括號、空的取代、只換結尾")
    same(b(.listDirectory) { $0.listSort = .time }.command, "ls -t", "ls 依時間")
    same(b(.listDirectory) { $0.showAll = true; $0.longFormat = true; $0.humanSizes = true; $0.reverse = true; $0.listSort = .size }.command,
         "ls -alhrS", "ls 選項順序 a l h r S")
    same(b(.listDirectory) { $0.paths = ["/etc/*.conf"] }.command, "ls /etc/*.conf", "ls 萬用字元")
    same(file([]).first?.command, nil, "檔案類型沒填")

    print("\n== 4. 管線規則")
    same(pipelineCommand([text("a"), save("f")]), "echo a > f", "文字存成檔案")
    same(pipelineCommand([read(["x"]), b(.search) { $0.text = "e" }, save("o")]), "cat x | grep -i -F -- e > o", "過濾後存檔")
    same(pipelineCommand([text("b\na"), b(.sort), save("f")]), "cat <<'EOF' | sort > f\nb\na\nEOF", "多行文字：內容接在最後")
    same(pipelineCommand([save("o")]), nil, "只有存到檔案 → nil")
    same(pipelineCommand([save("o"), read(["x"])]), nil, "存到檔案不在最後 → nil")
    same(pipelineCommand([read(["x"]), save("o"), b(.sort)]), nil, "存到檔案後面還有拼塊 → nil")
    same(pipelineCommand(copy(["a"], "b") + [save("o")]), nil, "寫入拼塊後面不能存檔")
    same(pipelineCommand(cd("/") + [save("o")]), nil, "目錄操作後面不能存檔")
    same(pipelineCommand(file(["a"]) + [b(.search) { $0.text = "ELF" }]), "file a | grep -i -F -- ELF", "檔案類型可以接過濾")
    check(!pipelineIsWrite([read(["x"])]) && !pipelineIsWrite([text("a")]), "pipelineIsWrite：讀取、文字不是寫入")
    check(pipelineIsWrite([read(["x"]), save("o")]) && pipelineIsWrite(copy(["a"], "b")) && pipelineIsWrite(mkdir("d")),
          "pipelineIsWrite：存檔、複製、建立目錄是寫入")
    let sorted = try await LocalShell().runCollecting(pipelineCommand([text("b\n$HOME\na"), b(.sort)])!)
    check(sorted.stdout == "$HOME\na\nb\n", "多行文字在真正的 shell 原樣輸入（\(sorted.stdout.debugDescription)）")

    print("\n== 5. 分類")
    // 階段 06 起共 29 種（完整檢查見 vt-device-blocks 第 5 段）；這裡只確認階段 05 的 26 種性質不變
    let k = Array(BlockKind.allCases.prefix(26))
    check(BlockKind.allCases.count >= 26 && k.last == .rename, "階段 05 的 26 種都還在、順序不變")
    check(Array(BlockCategory.allCases.map(\.title).prefix(6)) == ["資料來源", "過濾與處理", "輸出", "檔案", "目錄", "說明"], "前 6 個分類的名稱與順序（階段 07 起第 7 個見 vt-shell-blocks）")
    check(k.filter(\.isSink) == [.saveToFile] && k.filter { $0.category == .output } == [.saveToFile], "isSink、輸出類")
    check(Set(k.filter { $0.category == .file }) == [.fileType, .download, .touchFile, .copy, .move, .remove, .rename], "檔案類 7 種")
    check(Set(k.filter(\.isWrite)) == [.makeDirectory, .removeDirectory, .saveToFile, .download, .touchFile, .copy, .move, .remove, .rename], "isWrite")
    check(k.filter(\.isSource).count == 16 && k.filter(\.isSource).contains(.text) && !k.filter(\.isSource).contains(.saveToFile), "isSource")
    check(ReadMode.allCases.count >= 7 && ListSort.allCases.count == 3, "ReadMode 7 種、ListSort 3 種")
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

/// 在分頁 m 執行一條管線（和使用者在畫面上操作相同：設定拼塊 → 執行 → 寫入時確認），回傳 StepResult 與問題
@MainActor func perform(_ m: WorkspaceModel, _ pipeline: [Block]) async -> (StepResult?, [String]) {
    var notes: [String] = []
    m.blocks = pipeline
    let before = m.log.count, dirBefore = m.cwdDisplay
    guard m.canRun else { return (nil, ["canRun 是 false：\(pipelineDisplay(pipeline) ?? "nil")"]) }
    m.run()
    while m.isPreparing { try? await Task.sleep(for: .milliseconds(20)) }   // 階段 12 起：有萬用字元時先查詢符合的檔案
    if pipelineIsWrite(pipeline) {
        if m.pendingConfirmation != pipelineCommand(pipeline) || m.log.count != before {
            notes.append("寫入前應該先等待確認（pending=\(m.pendingConfirmation ?? "nil")）")
        }
        if m.pendingIsDestructive != (pipeline.first?.kind == .remove) { notes.append("pendingIsDestructive 錯誤") }
        m.confirmRun()
    }
    await waitIdle(m)
    guard m.log.count == before + 1, let e = m.log.last else { return (nil, notes + ["應該新增一筆紀錄"]) }
    if e.command != pipelineDisplay(pipeline) { notes.append("紀錄的指令 \(e.command)") }
    if e.directory != dirBefore { notes.append("紀錄的位置 \(e.directory)，應為 \(dirBefore)") }
    let st = step(from: pipeline)!
    var r = StepResult(step: st, output: e.output, exitCode: e.exitCode, cwdAfter: m.shell?.cwd ?? "")
    if case .run = st {} else if e.exitCode != 0 { r.error = e.output }
    return (r, notes)
}

/// 用 App 的 WorkspaceTabs 做完第 9、10 章
@MainActor func workspace() async throws {
    let conn = try await connect()
    for (chapter, map) in [(chapter09, chapter09Blocks), (chapter10, chapter10Blocks)] {
        print("\n== \(chapter.number == 9 ? 6 : 7). WorkspaceTabs：用工作區做完第 \(chapter.number) 章")
        let prep = try await conn.runCollecting("cd && { " + chapter.setup + "; }")
        guard prep.exitCode == 0 else { check(false, "準備練習環境：\(prep.stderr)"); continue }
        let tabs = WorkspaceTabs(connection: conn)
        await tabs.startFirst()
        let t1 = tabs.selected
        guard let shell = t1.shell else { check(false, "startFirst() 建立工作階段：\(t1.startError ?? "")"); continue }
        check(tabs.tabs.count == 1 && t1.title == "終端機 1" && t1.cwdDisplay == "~", "一開始只有「終端機 1」，位置 ~")

        for ex in chapter.exercises {
            var results: [StepResult] = [], notes: [String] = []
            var second: WorkspaceModel?
            for op in map[ex.label]! {
                switch op {
                case .run(let p):
                    let (r, n) = await perform(t1, p); notes += n
                    if let r { results.append(r) }
                case .start(let p):
                    // 第 10 題：開新分頁執行 tail -f，不等它結束
                    let t2 = await tabs.addTab()
                    second = t2
                    if tabs.selectedID != t2.id || tabs.tabs.count != 2 || t2.title != "終端機 2" { notes.append("addTab 應該新增並選取「終端機 2」") }
                    t2.blocks = p
                    t2.run()
                    await waitFor(5) { (t2.log.last?.output ?? "").contains("first line") }
                    if !t2.isRunning { notes.append("tail -f 應該持續執行") }
                    if !tabs.anyRunning || t1.isRunning { notes.append("anyRunning／分頁各自的 isRunning 錯誤") }
                    tabs.select(t1.id)
                    if tabs.selected.id != t1.id { notes.append("select 應該切回終端機 1") }
                    results.append(StepResult(step: step(from: op)!))
                case .stop:
                    guard let t2 = second else { notes.append("沒有第二個分頁"); continue }
                    await waitFor(5) { (t2.log.last?.output ?? "").contains("another line") }
                    if !t2.isRunning { notes.append("附加之後 tail -f 應該仍在執行") }
                    t2.stop(); await waitIdle(t2)
                    results.append(StepResult(step: .stop, output: t2.log.last?.output ?? ""))
                    tabs.close(t2.id)
                    if tabs.tabs.count != 1 || tabs.selected.id != t1.id { notes.append("關閉分頁 2 後應該剩終端機 1") }
                }
            }
            let problems = notes + (try await ex.check(ExerciseContext(session: shell, results: results)))
            check(problems.isEmpty, "第 \(ex.label) 題（目前位置 \(t1.cwdDisplay)）" + (problems.isEmpty ? "" : "：\(problems)"))
        }
        _ = try await conn.runCollecting("cd && { " + chapter.teardown + "; }")
    }

    print("\n== 8. 存到檔案的加入規則、上移下移、刪除的確認")
    let tabs = WorkspaceTabs(connection: conn)
    await tabs.startFirst()
    let m = tabs.selected
    m.blocks = []
    m.add(.saveToFile); check(m.blocks.isEmpty, "空的管線不能加存到檔案")
    m.add(.readFile); m.add(.saveToFile); check(m.blocks.map(\.kind) == [.readFile, .saveToFile], "資料來源後面加存到檔案")
    let sinkID = m.blocks[1].id
    m.add(.saveToFile); check(m.blocks.map(\.kind) == [.readFile, .saveToFile] && m.blocks[1].id != sinkID, "再加存到檔案 → 換掉最後一塊")
    m.add(.search); check(m.blocks.map(\.kind) == [.readFile, .search, .saveToFile], "過濾插在存到檔案前面")
    m.add(.sort); check(m.blocks.map(\.kind) == [.readFile, .search, .sort, .saveToFile], "第二個過濾也插在存到檔案前面")
    m.move(m.blocks[2].id, up: false); check(m.blocks.map(\.kind) == [.readFile, .search, .sort, .saveToFile], "過濾不能和存到檔案交換")
    m.move(m.blocks[2].id, up: true); check(m.blocks.map(\.kind) == [.readFile, .sort, .search, .saveToFile], "過濾之間可以交換")
    m.move(m.blocks[3].id, up: true); check(m.blocks.map(\.kind) == [.readFile, .sort, .search, .saveToFile], "存到檔案本身不能上移")
    m.add(.text); check(m.blocks.map(\.kind) == [.text, .sort, .search, .saveToFile], "換資料來源保留過濾與存到檔案")
    m.add(.copy); check(m.blocks.map(\.kind) == [.copy], "檔案操作 → 只剩這一塊")
    m.add(.saveToFile); check(m.blocks.map(\.kind) == [.copy], "檔案操作後面不能存檔")
    m.add(.changeDirectory); m.add(.saveToFile); check(m.blocks.map(\.kind) == [.changeDirectory], "目錄操作後面不能存檔")

    m.blocks = [b(.remove) { $0.paths = ["~/vt-never-exists"] }]
    let n = m.log.count
    m.run()
    check(m.pendingConfirmation == "rm ~/vt-never-exists" && m.pendingIsDestructive, "刪除：等待確認並標示危險")
    m.cancelConfirmation()
    check(m.pendingConfirmation == nil && !m.pendingIsDestructive && m.log.count == n, "取消刪除：不執行、不加紀錄")
    m.blocks = [text("x"), save("~/vt-cancel.txt")]
    m.run()
    check(m.pendingConfirmation == "echo x > ~/vt-cancel.txt" && !m.pendingIsDestructive, "存到檔案也要確認（不是刪除）")
    m.cancelConfirmation()
    let exists = try await conn.runCollecting("test -e ~/vt-cancel.txt").exitCode == 0
    check(!exists, "取消後沒有建立檔案")

    print("\n== 9. 分頁")
    let a = await tabs.addTab(), c = await tabs.addTab()
    check(tabs.tabs.map(\.title) == ["終端機 1", "終端機 2", "終端機 3"] && tabs.selectedID == c.id, "新增兩個分頁並選取最後一個")
    check(a.shell != nil && a.cwdDisplay == "~", "新分頁有自己的工作階段，從家目錄開始")
    a.blocks = cd("/etc"); a.run(); await waitIdle(a)
    check(a.cwdDisplay == "/etc" && m.cwdDisplay == "~", "各分頁的目前位置互不影響")
    tabs.close(c.id); check(tabs.tabs.count == 2 && tabs.selectedID == a.id, "關閉選取中的最後一個分頁 → 選取新的最後一個")
    let d = await tabs.addTab()
    check(d.title == "終端機 4", "關掉的號碼不重複使用（\(d.title)）")
    tabs.select(a.id); tabs.close(a.id)
    check(tabs.tabs.map(\.title) == ["終端機 1", "終端機 4"] && tabs.selectedID == d.id, "關閉中間的分頁 → 選取同一個位置")
    tabs.select(UUID()); check(tabs.selectedID == d.id, "select 不存在的 id 不改變")
    d.blocks = [read(["/dev/zero"]), b(.search) { $0.text = "vt-never" }]
    d.run(); try await Task.sleep(for: .milliseconds(500))
    check(d.isRunning && tabs.anyRunning, "執行中")
    tabs.close(d.id)
    check(!d.isRunning && tabs.tabs.count == 1 && !tabs.anyRunning, "關閉執行中的分頁會先停止")
    tabs.close(m.id); check(tabs.tabs.count == 1, "只剩一個分頁時不能關閉")
    await conn.close()
}
try await run()
