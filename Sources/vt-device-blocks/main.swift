// 驗收 inkling 寫的第 11 章拼塊（複製位元組 dd、位元組內容 od、終端機裝置）與工作區的終端機模式
// （App/VisualTerminal 的 Block*.swift、Pipeline.swift、WorkspaceModel.swift、WorkspaceTabs.swift 符號連結）：
// 1. 用拼塊重組 linuxfun 第 11 章 14 題，逐字比對指令，並在測試伺服器上執行、套用同一套檢查
// 2. 邊界情況、管線規則、分類
// 3. 用 App 的 WorkspaceTabs／WorkspaceModel 做完第 11 章（第 13 題用兩個分頁：分頁 2 終端機裝置、分頁 1 送文字過去）
import Foundation
import VisualTerminalCore
import VisualTerminalExercises

var failures = 0, total = 0
@MainActor func check(_ ok: Bool, _ name: String) { total += 1; print(ok ? "✅" : "❌", name); if !ok { failures += 1 } }
@MainActor func same(_ got: String?, _ want: String?, _ name: String) {
    check(got == want, "\(name)：\(got.map { "`\($0)`" } ?? "nil")" + (got == want ? "" : "（應為 \(want.map { "`\($0)`" } ?? "nil")）"))
}
func b(_ k: BlockKind, _ f: (inout Block) -> Void = { _ in }) -> Block { var x = Block(kind: k); f(&x); return x }
func ls(_ paths: [String], a: Bool = false, l: Bool = false, h: Bool = false) -> [Block] {
    [b(.listDirectory) { $0.paths = paths; $0.showAll = a; $0.longFormat = l; $0.humanSizes = h }]
}
func read(_ paths: [String]) -> [Block] { [b(.readFile) { $0.paths = paths }] }
func file(_ paths: [String]) -> [Block] { [b(.fileType) { $0.paths = paths }] }
func dd(_ src: String, _ dst: String, count: Int = 1, bs: Int = 512) -> Block {
    b(.copyBytes) { $0.source = src; $0.path = dst; $0.count = count; $0.blockSize = bs }
}
func od(_ paths: [String], _ f: ByteFormat = .octal) -> Block { b(.byteDump) { $0.paths = paths; $0.byteFormat = f } }
func cd(_ p: String) -> [Block] { [b(.changeDirectory) { $0.target = .path; $0.path = p }] }
func text(_ t: String) -> Block { b(.text) { $0.text = t } }
func save(_ p: String) -> Block { b(.saveToFile) { $0.path = p } }
let terminal = [b(.terminalDevice)]

/// 第 13 題：分頁 1 送到「分頁 2 顯示的裝置」；組指令時先用這個代號，執行時換成真正的裝置
let ttyPlaceholder = "/dev/pts/N"

/// 一個操作：執行一條管線（可能預期失敗）、在分頁 2 開終端機裝置、把文字送到分頁 2、停止分頁 2
enum Op { case run([Block]), mayFail([Block]), startTerminal([Block]), send(String), stop }

let chapter11Blocks: [String: [Op]] = [
    "1": [.run(ls(["/bin/cat", "/bin/dd", "/bin/echo"])), .run(file(["/bin/cat", "/bin/dd", "/bin/echo"]))],
    "2": [.run(ls(["/boot/vm*"], l: true, h: true))],
    "3": [.run([b(.makeDirectory) { $0.path = "~/test" }]), .run(cd("~/test")),
          .run([dd("/dev/zero", "zeroes.txt", bs: 100)]), .run([od(["zeroes.txt"])])],
    "4": [.run([dd("/dev/random", "random.txt", bs: 100)]), .run([od(["random.txt"])])],
    "5": [.mayFail(ls(["/dev/sd*", "/dev/hd*"], l: true)), .mayFail(ls(["/dev/tty*", "/dev/input/mou*"], l: true))],
    "6": [.run(read(["/etc/hosts", "/etc/resolv.conf"]))],
    "7": [.run(ls(["/etc/skel/"], a: true, l: true))],
    "8": [.run(read(["/proc/cpuinfo"]))],
    "9": [.run(read(["/proc/interrupts"])), .run(ls(["/proc/interrupts"], l: true))],
    "10": [.mayFail(cd("/root")), .mayFail(ls(["/root"], a: true))],
    "11": [.run(ls(["/sbin/ifconfig", "/sbin/fdisk", "/sbin/parted", "/sbin/shutdown", "/sbin/grub-install"], l: true))],
    "12": [.run(file(["/var/log", "/var/spool"]))],
    "13": [.startTerminal(terminal), .send("Hello"), .stop],
    "14": [.run([b(.manual) { $0.topic = "random"; $0.section = 4 }])],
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

func sendPipeline(_ t: String, to device: String) -> [Block] { [text(t), save(device)] }

func step(from op: Op) -> ExerciseStep? {
    switch op {
    case .run(let p): return step(from: p)
    case .mayFail(let p): return step(from: p).map(ExerciseStep.mayFail)
    case .startTerminal(let p): return pipelineCommand(p).map(ExerciseStep.startTerminal)
    case .send(let t):
        return pipelineCommand(sendPipeline(t, to: ttyPlaceholder))
            .map { .runWithSecondTTY($0.replacingOccurrences(of: ttyPlaceholder, with: "{tty}")) }
    case .stop: return .stop
    }
}

func display(_ op: Op) -> String {
    switch op {
    case .run(let p), .mayFail(let p): return pipelineDisplay(p) ?? "nil"
    case .startTerminal(let p): return "［第二個終端機］" + (pipelineDisplay(p) ?? "nil")
    case .send(let t): return pipelineDisplay(sendPipeline(t, to: ttyPlaceholder)) ?? "nil"
    case .stop: return "［第二個終端機］Ctrl-C"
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
    print("== 1. 第 11 章：拼塊組出的操作和題目逐字相同")
    let derived = verbatim(chapter11, chapter11Blocks)
    print("\n== 2. 第 11 章：在測試伺服器上用拼塊的操作做練習")
    let conn = try await connect()
    let ch = Chapter(number: 11, title: chapter11.title, setup: chapter11.setup, teardown: chapter11.teardown, exercises: derived)
    for r in try await runChapter(ch, on: conn) {
        check(r.passed, "第 \(r.exercise.label) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)"))
    }
    await conn.close()

    print("\n== 3. 指令組裝的邊界情況")
    same(dd("/dev/zero", "zeroes.txt", bs: 100).command, "dd if=/dev/zero of=zeroes.txt count=1 bs=100", "dd（課本的例子）")
    same(b(.copyBytes).command, nil, "dd 沒填")
    same(b(.copyBytes) { $0.source = "/dev/zero" }.command, nil, "dd 沒填目的地")
    same(b(.copyBytes) { $0.path = "x" }.command, nil, "dd 沒填來源")
    same(String(Block(kind: .copyBytes).count), "1", "dd 預設次數 1")
    same(String(Block(kind: .copyBytes).blockSize), "512", "dd 預設區塊 512")
    same(dd("a", "b", count: 0).command, nil, "dd 次數 0 → nil")
    same(dd("a", "b", bs: 0).command, nil, "dd 區塊 0 → nil")
    same(dd(" ~/a b ", " ~/c ").command, "dd if=\"$HOME\"/'a b' of=\"$HOME\"/c count=1 bs=512", "dd：~ 寫成 \"$HOME\"、空白、去頭尾空白")
    same(dd("$(id)", "x;y").command, "dd if='$(id)' of='x;y' count=1 bs=512", "dd：惡意字串加引號")
    same(dd("/dev/zero", "/dev/sda").command, nil, "dd 不寫入裝置（/dev/sda）")
    same(dd("/dev/zero", " /dev/null").command, nil, "dd 不寫入裝置（/dev/null 也不行）")
    same(od(["zeroes.txt"]).command, "od zeroes.txt", "od 預設八進位")
    same(od(["a", "b c"], .character).command, "od -c a 'b c'", "od -c、含空白")
    same(od(["-x"], .hex).command, "od -t x1 -- -x", "od -t x1、- 開頭加 --")
    same(od(["*.bin"]).command, "od *.bin", "od 萬用字元")
    same(od(["", " "]).command, nil, "od 沒填")
    same(b(.terminalDevice).command, "tty; who am i; sleep infinity", "終端機裝置（保持開啟）")
    same(b(.terminalDevice) { $0.keepOpen = false }.command, "tty; who am i", "終端機裝置（不保持開啟）")
    check(Block(kind: .terminalDevice).keepOpen && Block(kind: .byteDump).byteFormat == .octal, "預設：保持開啟、八進位")
    same(b(.manual) { $0.topic = "random"; $0.section = 4 }.command, "MANPAGER=cat MANWIDTH=80 man 4 random | col -bx", "說明文件第 4 節（第 14 題）")

    print("\n== 4. 管線規則")
    same(pipelineCommand([od(["z"]), b(.head) { $0.count = 3 }]), "od z | head -n 3", "od 可以接過濾")
    same(pipelineCommand([od(["z"]), save("o")]), "od z > o", "od 可以存到檔案")
    same(pipelineCommand(terminal + [b(.search) { $0.text = "pts" }]), nil, "終端機裝置不能接過濾")
    same(pipelineCommand(terminal + [save("o")]), nil, "終端機裝置不能存到檔案")
    same(pipelineCommand([od(["z"])] + terminal), nil, "終端機裝置不能放在後面")
    same(pipelineCommand([dd("a", "b"), save("o")]), nil, "dd 是寫入拼塊，不能存到檔案")
    same(pipelineCommand([dd("a", "b"), b(.head)]), nil, "dd 不能接過濾")
    same(pipelineCommand(sendPipeline("Hello", to: "/dev/pts/0")), "echo Hello > /dev/pts/0", "第 13 題：文字送到另一個終端機")
    check(pipelineIsTerminal(terminal) && !pipelineIsTerminal([od(["z"])]) && !pipelineIsTerminal(terminal + terminal), "pipelineIsTerminal")
    check(pipelineIsWrite([dd("a", "b")]) && !pipelineIsWrite([od(["z"])]) && !pipelineIsWrite(terminal), "pipelineIsWrite：dd 是寫入，od、終端機裝置不是")

    print("\n== 5. 分類")
    // 階段 07 起共 33 種（完整檢查見 vt-shell-blocks 第 5 段）；這裡只確認階段 06 的 29 種
    let k = Array(BlockKind.allCases.prefix(29))
    check(BlockKind.allCases.count >= 29 && Array(k.suffix(3)) == [.copyBytes, .byteDump, .terminalDevice], "階段 06 的 29 種都還在，新的 3 種在第 27～29 個（\(BlockKind.allCases.count)）")
    check(Set(k.filter { $0.category == .file }) == [.fileType, .download, .touchFile, .copy, .move, .remove, .rename, .copyBytes, .byteDump], "檔案類 9 種")
    check(BlockKind.terminalDevice.category == .source && BlockKind.terminalDevice.isSource, "終端機裝置是資料來源")
    check(Set(k.filter(\.isTerminal)) == [.terminalDevice], "isTerminal")
    check(BlockKind.copyBytes.isWrite && BlockKind.copyBytes.isSource && !BlockKind.byteDump.isWrite && BlockKind.byteDump.isSource, "dd 寫入、od 不是")
    check(k.filter { [.copyBytes, .byteDump, .terminalDevice].contains($0) }.allSatisfy { !$0.isSink && !$0.isNavigation }, "新種類不是 sink、不是目錄操作")
    check(ByteFormat.allCases.map(\.title) == ["八進位", "字元（-c）", "十六進位（-t x1）"], "ByteFormat")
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
@MainActor func perform(_ m: WorkspaceModel, _ pipeline: [Block], mayFail: Bool = false) async -> (StepResult?, [String]) {
    var notes: [String] = []
    m.blocks = pipeline
    let before = m.log.count, dirBefore = m.cwdDisplay
    guard m.canRun else { return (nil, ["canRun 是 false：\(pipelineDisplay(pipeline) ?? "nil")"]) }
    m.run()
    if pipelineIsWrite(pipeline) {
        if m.pendingConfirmation != pipelineCommand(pipeline) || m.log.count != before {
            notes.append("寫入前應該先等待確認（pending=\(m.pendingConfirmation ?? "nil")）")
        }
        if m.pendingIsDestructive { notes.append("dd／存到檔案不是刪除，pendingIsDestructive 應該是 false") }
        m.confirmRun()
    } else if m.pendingConfirmation != nil {
        notes.append("不是寫入，不應該要求確認")
    }
    await waitIdle(m)
    guard m.log.count == before + 1, let e = m.log.last else { return (nil, notes + ["應該新增一筆紀錄"]) }
    if e.command != pipelineDisplay(pipeline) { notes.append("紀錄的指令 \(e.command)") }
    if e.directory != dirBefore { notes.append("紀錄的位置 \(e.directory)，應為 \(dirBefore)") }
    var st = step(from: pipeline)!
    if mayFail { st = .mayFail(st) }
    var r = StepResult(step: st, output: e.output, exitCode: e.exitCode, cwdAfter: m.shell?.cwd ?? "")
    if !mayFail, case .run = st {} else if !mayFail, e.exitCode != 0 { r.error = e.output }
    return (r, notes)
}

/// 用 App 的 WorkspaceTabs 做完第 11 章
@MainActor func workspace() async throws {
    let conn = try await connect()
    print("\n== 6. WorkspaceTabs：用工作區做完第 11 章")
    let prep = try await conn.runCollecting("cd && { " + chapter11.setup + "; }")
    guard prep.exitCode == 0 else { check(false, "準備練習環境：\(prep.stderr)"); return }
    let tabs = WorkspaceTabs(connection: conn)
    await tabs.startFirst()
    let t1 = tabs.selected
    guard let shell = t1.shell else { check(false, "startFirst() 建立工作階段：\(t1.startError ?? "")"); return }

    for ex in chapter11.exercises {
        var results: [StepResult] = [], notes: [String] = []
        var second: WorkspaceModel?
        for op in chapter11Blocks[ex.label]! {
            switch op {
            case .run(let p):
                let (r, n) = await perform(t1, p); notes += n
                if let r { results.append(r) }
            case .mayFail(let p):
                let (r, n) = await perform(t1, p, mayFail: true); notes += n
                if let r { results.append(r) }
            case .startTerminal(let p):
                let t2 = await tabs.addTab()
                second = t2
                t2.blocks = p
                t2.run()
                if t2.pendingConfirmation != nil { notes.append("終端機裝置不應該要求確認") }
                await waitFor(5) { (t2.log.last?.output ?? "").contains("pts/") && (t2.log.last?.output ?? "").contains("tester") }
                if !t2.isRunning { notes.append("終端機裝置應該保持開啟（isRunning）") }
                if t2.log.last?.command != "tty; who am i; sleep infinity" { notes.append("分頁 2 的紀錄：\(t2.log.last?.command ?? "nil")") }
                tabs.select(t1.id)
                results.append(StepResult(step: step(from: op)!))
            case .send(let t):
                guard let t2 = second,
                      let tty = (t2.log.last?.output ?? "").split(separator: "\n").first(where: { $0.hasPrefix("/dev/") }) else {
                    notes.append("分頁 2 沒有顯示裝置名稱"); continue
                }
                let (r, n) = await perform(t1, sendPipeline(t, to: String(tty))); notes += n
                if let r { results.append(r) }
            case .stop:
                guard let t2 = second else { notes.append("沒有第二個分頁"); continue }
                await waitFor(5) { (t2.log.last?.output ?? "").contains("Hello") }
                if !t2.isRunning { notes.append("收到文字之後終端機裝置應該仍在執行") }
                t2.stop(); await waitIdle(t2)
                try? await Task.sleep(for: .seconds(1))
                results.append(StepResult(step: .stop, output: t2.log.last?.output ?? ""))
                tabs.close(t2.id)
            }
        }
        let problems = notes + (try await ex.check(ExerciseContext(session: shell, results: results)))
        check(problems.isEmpty, "第 \(ex.label) 題（目前位置 \(t1.cwdDisplay)）" + (problems.isEmpty ? "" : "：\(problems)"))
    }
    _ = try await conn.runCollecting("cd && { " + chapter11.teardown + "; }")

    print("\n== 7. 加入拼塊的規則")
    let m = tabs.selected
    m.blocks = []
    m.add(.readFile); m.add(.search); m.add(.terminalDevice)
    check(m.blocks.map(\.kind) == [.terminalDevice], "加入終端機裝置 → 只剩這一塊")
    m.add(.search); check(m.blocks.map(\.kind) == [.terminalDevice], "終端機裝置後面不能加過濾")
    m.add(.saveToFile); check(m.blocks.map(\.kind) == [.terminalDevice], "終端機裝置後面不能存到檔案")
    m.add(.readFile); check(m.blocks.map(\.kind) == [.readFile], "換成資料來源 → 取代終端機裝置")
    m.add(.copyBytes); check(m.blocks.map(\.kind) == [.copyBytes], "dd 是寫入拼塊 → 只剩這一塊")
    m.add(.byteDump); m.add(.head); check(m.blocks.map(\.kind) == [.byteDump, .head], "od 可以接過濾")
    m.blocks = [dd("/dev/zero", "/dev/sda")]
    check(!m.canRun || pipelineCommand(m.blocks) == nil, "dd 寫入裝置：組不出指令")
    m.run(); check(m.pendingConfirmation == nil && !m.isRunning, "dd 寫入裝置：不執行、不要求確認")
    await conn.close()
}

try await run()
exit(failures == 0 ? 0 : 1)
