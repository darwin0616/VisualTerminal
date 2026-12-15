// 驗收 inkling 寫的拼塊（App/VisualTerminal/Blocks.swift 的符號連結）：
// 1. 用拼塊重組 linuxfun 第 8 章 18 題，逐字比對指令，並在測試伺服器上執行、套用同一套檢查
// 2. 邊界情況與管線規則
import Foundation
import VisualTerminalCore
import VisualTerminalExercises

var failures = 0, total = 0
@MainActor func check(_ ok: Bool, _ name: String) { total += 1; print(ok ? "✅" : "❌", name); if !ok { failures += 1 } }
@MainActor func same(_ got: String?, _ want: String?, _ name: String) {
    check(got == want, "\(name)：\(got.map { "`\($0)`" } ?? "nil")" + (got == want ? "" : "（應為 \(want.map { "`\($0)`" } ?? "nil")）"))
}
func b(_ k: BlockKind, _ f: (inout Block) -> Void = { _ in }) -> Block { var x = Block(kind: k); f(&x); return x }
func cd(_ t: DirectoryTargetKind, _ p: String = "") -> [Block] { [b(.changeDirectory) { $0.target = t; $0.path = p }] }
func ls(_ paths: [String] = [""], a: Bool = false, l: Bool = false, h: Bool = false) -> [Block] {
    [b(.listDirectory) { $0.paths = paths; $0.showAll = a; $0.longFormat = l; $0.humanSizes = h }]
}

/// 每一題用哪些拼塊（每個元素是一次「執行」的整條管線）
let chapter08Blocks: [Int: [[Block]]] = [
    1: [[b(.currentDirectory)]],
    2: [cd(.path, "/etc")],
    3: [cd(.home)],
    4: [cd(.path, "/boot/grub")],
    5: [cd(.parent)],
    6: [cd(.root)],
    7: [ls()],
    8: [ls(l: true)],
    9: [ls(["/etc"])],
    10: [ls(["/bin", "/sbin"])],
    11: [ls(["~"])],
    12: [ls(["~"], a: true, l: true)],
    13: [ls(["/boot"], l: true, h: true)],
    14: [[b(.makeDirectory) { $0.path = "~/testdir" }]],
    15: [cd(.path, "/etc"), [b(.makeDirectory) { $0.path = "~/newdir" }]],
    16: [[b(.makeDirectory) { $0.path = "~/dir1/dir2/dir3"; $0.createParents = true }]],
    17: [[b(.removeDirectory) { $0.path = "~/testdir" }]],
    18: [cd(.path, "/bin"),
         [b(.directoryStack) { $0.stackAction = .push; $0.path = "/lib" }],
         [b(.directoryStack) { $0.stackAction = .push; $0.path = "/proc" }],
         [b(.directoryStack) { $0.stackAction = .pop }],
         [b(.directoryStack) { $0.stackAction = .pop }],
         [b(.manual) { $0.topic = "bash" }, b(.search) { $0.text = "pushd"; $0.ignoreCase = false }]],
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

@MainActor func run() async throws {
    print("== 1. 第 8 章：拼塊組出的操作和題目逐字相同")
    var derived: [Exercise] = []
    for ex in chapter08.exercises {
        let pipelines = chapter08Blocks[ex.number]!
        let steps = pipelines.compactMap(step(from:))
        let got = steps.map(\.description), want = ex.steps.map(\.description)
        let displays = pipelines.map { pipelineDisplay($0) ?? "nil" }
        check(steps.count == pipelines.count && got == want && displays == want,
              "第 \(ex.number) 題：\(got.joined(separator: " ; "))" + (got == want && displays == want ? "" : "（應為 \(want.joined(separator: " ; "))；顯示 \(displays)）"))
        derived.append(Exercise(ex.number, ex.question, zh: ex.questionZh, book: ex.bookSolution, steps: steps,
                                note: ex.note, check: ex.check))
    }

    print("\n== 2. 在測試伺服器上用拼塊的操作做練習")
    let ch = Chapter(number: 8, title: chapter08.title, setup: chapter08.setup, teardown: chapter08.teardown, exercises: derived)
    let conn = try await SSHConnection.connect(host: "127.0.0.1", port: 2222, username: "tester", password: "tester") { _ in true }
    let reports = try await runChapter(ch, on: conn)
    for r in reports { check(r.passed, "第 \(r.exercise.number) 題 \(r.exercise.questionZh)" + (r.passed ? "" : "：\(r.failures)")) }
    await conn.close()

    print("\n== 3. 指令組裝的邊界情況")
    same(ls(["", " /etc "]).first?.command, "ls /etc", "空路徑忽略、去頭尾空白")
    same(ls(["-weird"]).first?.command, "ls -- -weird", "路徑以 - 開頭加 --")
    same(ls(["my dir", "~/a b"]).first?.command, "ls 'my dir' ~/'a b'", "含空白的路徑")
    same(ls(a: true).first?.command, "ls -a", "只勾隱藏檔")
    same(ls(a: true, h: true).first?.command, "ls -ah", "a、h 的順序")
    same(ls(["$(id)"]).first?.command, "ls '$(id)'", "惡意路徑加引號")
    same(b(.makeDirectory).command, nil, "建立目錄沒填路徑")
    same(b(.makeDirectory) { $0.path = "  " }.command, nil, "建立目錄只有空白")
    same(b(.makeDirectory) { $0.path = "-x" }.command, "mkdir -- -x", "建立目錄以 - 開頭")
    same(b(.removeDirectory) { $0.path = "a/b"; $0.createParents = true }.command, "rmdir -p a/b", "刪除空目錄 -p")
    same(b(.manual) { $0.topic = "passwd"; $0.section = 5 }.command, "MANPAGER=cat MANWIDTH=80 man 5 passwd | col -bx", "man 指定章節")
    same(b(.manual) { $0.topic = "route"; $0.manualMode = .summary }.command, "whatis route", "whatis")
    same(b(.manual) { $0.topic = "syslog"; $0.manualMode = .keyword }.command, "man -k syslog", "man -k")
    same(b(.manual) { $0.topic = "whois"; $0.manualMode = .location }.command, "whereis -m whois", "whereis -m")
    same(b(.manual) { $0.topic = "a; id" }.command, "MANPAGER=cat MANWIDTH=80 man 'a; id' | col -bx", "man 惡意字串")
    same(b(.manual) { $0.topic = "bash"; $0.section = 12 }.command, "MANPAGER=cat MANWIDTH=80 man bash | col -bx", "章節超出範圍視為不指定")
    same(b(.manual).command, nil, "說明文件沒填")
    same(b(.currentDirectory).command, "pwd", "目前位置")

    print("\n== 4. 目錄操作與顯示")
    check(b(.changeDirectory) { $0.target = .previous }.directoryAction == .cd(.previous), "cd - 的動作")
    check(b(.changeDirectory) { $0.target = .path; $0.path = " /etc " }.directoryAction == .cd(.path("/etc")), "cd 路徑去空白")
    check(b(.changeDirectory) { $0.target = .path }.directoryAction == nil, "cd 沒填路徑 → nil")
    check(b(.changeDirectory).command == nil && b(.directoryStack).command == nil, "目錄操作沒有 shell 指令")
    check(b(.directoryStack) { $0.stackAction = .push }.directoryAction == nil, "pushd 沒填路徑 → nil")
    same(b(.changeDirectory) { $0.target = .path; $0.path = "~/a b" }.displayCommand, "cd ~/'a b'", "cd 顯示")
    same(b(.changeDirectory) { $0.target = .previous }.displayCommand, "cd -", "cd - 顯示")
    same(b(.directoryStack) { $0.stackAction = .push; $0.path = "/lib" }.displayCommand, "pushd /lib", "pushd 顯示")
    same(b(.directoryStack) { $0.stackAction = .pop }.displayCommand, "popd", "popd 顯示")
    same(b(.search) { $0.text = "x" }.displayCommand, "grep -i -F -- x", "一般拼塊的顯示等於 command")

    print("\n== 5. 管線規則")
    same(pipelineCommand([b(.makeDirectory) { $0.path = "x" }, b(.countLines)]), nil, "寫入拼塊後面不可接過濾")
    same(pipelineCommand(ls() + [b(.search) { $0.text = "a" }]), "ls | grep -i -F -- a", "列出目錄可以接過濾")
    same(pipelineCommand(cd(.root)), nil, "切換目錄不是 shell 指令")
    check(pipelineAction(cd(.root) + ls()) == nil && pipelineCommand(cd(.root) + ls()) == nil, "切換目錄不可和其他拼塊組合")
    check(pipelineCommand(ls() + cd(.root)) == nil, "目錄操作不可接在後面")
    check(pipelineCommand(ls() + ls()) == nil, "兩個資料來源 → nil")
    check(pipelineAction([b(.directoryStack) { $0.stackAction = .pop }]) == .popd, "popd 單獨使用")
    same(pipelineDisplay(cd(.home)), "cd", "pipelineDisplay：cd")
    same(pipelineDisplay(ls(l: true)), "ls -l", "pipelineDisplay：一般管線")

    print("\n== 6. 分類")
    // 階段 05 起共 26 種、6 個分類（完整檢查見 vt-file-blocks 第 5 段）；這裡只確認階段 04 的 17 種性質不變
    let k: [BlockKind] = [.containerList, .containerLogs, .readFile, .search, .replace, .head, .tail, .countLines, .sort, .unique,
                          .currentDirectory, .listDirectory, .changeDirectory, .directoryStack, .makeDirectory, .removeDirectory, .manual]
    check(Set(k).count == 17 && Set(k).isSubset(of: Set(BlockKind.allCases)), "階段 04 的 17 種都還在")
    check(Set(k.filter(\.isNavigation)) == [.changeDirectory, .directoryStack], "isNavigation")
    check(Set(k.filter(\.isWrite)) == [.makeDirectory, .removeDirectory], "isWrite")
    check(Set(k.filter(\.isSource)) == [.containerList, .containerLogs, .readFile, .currentDirectory, .listDirectory, .makeDirectory, .removeDirectory, .manual], "isSource")
    check(k.filter { $0.category == .directory }.count == 6 && k.filter { $0.category == .help } == [.manual]
          && k.filter { $0.category == .filter }.count == 7, "category")
    check(Array(BlockCategory.allCases.map(\.title).prefix(2)) == ["資料來源", "過濾與處理"] && BlockCategory.allCases.map(\.title).contains("目錄")
          && BlockCategory.allCases.map(\.title).contains("說明"), "分類名稱")
    check(k.allSatisfy { !$0.title.isEmpty && !$0.symbol.isEmpty && !$0.summary.isEmpty }, "每種都有名稱、圖示、說明")

    try await workspace()
    print(failures == 0 ? "\n全部通過（\(total) 項）" : "\n失敗 \(failures)/\(total) 項")
}

@MainActor func waitIdle(_ m: WorkspaceModel) async {
    for _ in 0..<300 where m.isRunning { try? await Task.sleep(for: .milliseconds(50)) }
}

/// 用 App 的 WorkspaceModel 做完 18 題：和使用者在畫面上操作相同（設定拼塊 → 執行 → 寫入時確認）
@MainActor func workspace() async throws {
    print("\n== 7. WorkspaceModel：用工作區做完第 8 章")
    let conn = try await SSHConnection.connect(host: "127.0.0.1", port: 2222, username: "tester", password: "tester") { _ in true }
    _ = try await conn.runCollecting("cd && { " + chapter08.setup + "; }")
    let m = WorkspaceModel(connection: conn)
    check(!m.canRun, "start() 之前不能執行")
    await m.start()
    guard let shell = m.shell else { check(false, "start() 建立工作階段：\(m.startError ?? "")"); return }
    check(m.cwdDisplay == "~" && m.containers.contains("vt-sshd"), "start()：目前位置 ~、取得容器清單")

    for ex in chapter08.exercises {
        var results: [StepResult] = []
        var notes: [String] = []
        for pipeline in chapter08Blocks[ex.number]! {
            m.blocks = pipeline
            let before = m.log.count, dirBefore = m.cwdDisplay
            m.run()
            if pipeline.first!.kind.isWrite {
                if m.pendingConfirmation != pipelineCommand(pipeline) || m.log.count != before {
                    notes.append("寫入前應該先等待確認（pending=\(m.pendingConfirmation ?? "nil")）")
                }
                m.confirmRun()
            }
            await waitIdle(m)
            guard m.log.count == before + 1, let e = m.log.last else { notes.append("應該新增一筆紀錄"); continue }
            if e.command != pipelineDisplay(pipeline) { notes.append("紀錄的指令 \(e.command)") }
            if e.directory != dirBefore { notes.append("紀錄的位置 \(e.directory)，應為 \(dirBefore)") }
            let st = step(from: pipeline)!
            var r = StepResult(step: st, output: e.output, exitCode: e.exitCode, cwdAfter: shell.cwd)
            switch st {
            case .pushd, .popd: r.stack = e.output.trimmingCharacters(in: .newlines).split(separator: " ").map(String.init)
            case .cd:
                if e.output != "目前位置：\(shell.displayCwd)\n" { notes.append("cd 的輸出 \(e.output.debugDescription)") }
            default: break
            }
            if case .run = st {} else if e.exitCode != 0 { r.error = e.output }
            results.append(r)
        }
        let problems = notes + (try await ex.check(ExerciseContext(session: shell, results: results)))
        check(problems.isEmpty, "第 \(ex.number) 題（目前位置 \(m.cwdDisplay)）" + (problems.isEmpty ? "" : "：\(problems)"))
    }
    check(m.log.first(where: { $0.command == "ls /etc" })?.directory == "/", "紀錄保留執行時的位置（ls /etc 在 /）")

    print("\n== 8. WorkspaceModel：確認、錯誤、加入拼塊的規則")
    m.blocks = [b(.makeDirectory) { $0.path = "~/cancelled" }]
    let n = m.log.count
    m.run()
    check(m.pendingConfirmation == "mkdir ~/cancelled", "寫入拼塊先等待確認")
    m.cancelConfirmation()
    await waitIdle(m)
    let exists = try await conn.runCollecting("test -e ~/cancelled").exitCode == 0
    check(m.pendingConfirmation == nil && m.log.count == n && !exists, "取消確認：不執行、不加紀錄")

    let cwd = shell.cwd
    m.blocks = cd(.path, "/nope")
    m.run(); await waitIdle(m)
    check(m.log.last?.exitCode == 1 && (m.log.last?.output ?? "").contains("無法切換到 /nope") && shell.cwd == cwd,
          "cd 失敗：結束碼 1、顯示原因、位置不變（\(m.log.last?.output.debugDescription ?? "")）")
    m.blocks = [b(.directoryStack) { $0.stackAction = .pop }]
    m.run(); await waitIdle(m)
    check(m.log.last?.output == "目錄堆疊是空的\n" && m.log.last?.exitCode == 1, "popd 空堆疊")
    m.blocks = cd(.previous)
    check(m.command == "cd -", "預覽顯示等效指令 cd -")

    m.blocks = ls()
    m.add(.changeDirectory); check(m.blocks.map(\.kind) == [.changeDirectory], "加入切換目錄 → 只剩這一塊")
    m.add(.search); check(m.blocks.map(\.kind) == [.changeDirectory], "目錄操作後面不能加過濾")
    m.add(.listDirectory); check(m.blocks.map(\.kind) == [.listDirectory], "加入資料來源取代目錄操作")
    m.add(.search); check(m.blocks.map(\.kind) == [.listDirectory, .search], "資料來源後面加過濾")
    m.add(.makeDirectory); check(m.blocks.map(\.kind) == [.makeDirectory], "加入寫入拼塊 → 只剩這一塊")
    m.add(.countLines); check(m.blocks.map(\.kind) == [.makeDirectory], "寫入拼塊後面不能加過濾")
    m.add(.containerList); check(m.blocks.map(\.kind) == [.containerList], "加入資料來源取代寫入拼塊")
    m.blocks = ls() + [b(.search) { $0.text = "x" }]
    m.add(.readFile); check(m.blocks.map(\.kind) == [.readFile, .search], "換資料來源時保留後面的過濾（階段 02 的行為）")
    m.blocks = [b(.search) { $0.text = "x" }]
    m.add(.readFile); check(m.blocks.map(\.kind) == [.readFile, .search], "只有過濾時，資料來源插在最前面")

    m.blocks = [b(.readFile) { $0.paths = ["/dev/urandom"] }, b(.search) { $0.text = "vt-never-match" }]
    m.run()
    try await Task.sleep(for: .seconds(1))
    m.stop(); await waitIdle(m)
    check(m.log.last?.stopped == true && !m.isRunning && m.canRun, "停止執行後可以再執行")

    _ = try await conn.runCollecting("cd && { " + chapter08.teardown + "; }")
    await conn.close()
}
try await run()
