// 驗證 inkling 寫的「這台 Mac」：SessionModel.connectLocal() 與 WorkspaceModel 在本機 zsh 執行拼塊（符號連結到 App/VisualTerminal/）
import Foundation
import VisualTerminalCore

var failures = 0, total = 0
@MainActor func check(_ ok: Bool, _ name: String) { total += 1; print(ok ? "✅" : "❌", name); if !ok { failures += 1 } }
func b(_ k: BlockKind, _ f: (inout Block) -> Void = { _ in }) -> Block { var x = Block(kind: k); f(&x); return x }
func pgrepCount(_ pattern: String) -> Int {
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep"); p.arguments = ["-f", pattern]
    let o = Pipe(); p.standardOutput = o; try? p.run(); p.waitUntilExit()
    return String(decoding: o.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self).split(separator: "\n").count
}

@MainActor func run() async {
    print("== 1. SessionModel.connectLocal()")
    let m = SessionModel()
    let recentBefore = m.recentServers
    m.host = "192.168.10.110"; m.port = 2222; m.username = "tester"; m.password = "secret"
    m.errorMessage = "上次的錯誤"
    m.state = .connecting
    m.connectLocal()
    check(m.connection == nil && m.state == .connecting, "連線中（connecting）時按這台 Mac 無效")
    m.state = .disconnected
    m.connectLocal()
    check(m.state == .connected, "connectLocal → state == .connected")
    check(m.connection is LocalShell, "connection 是 LocalShell")
    check(m.errorMessage == nil, "清除先前的錯誤訊息")
    check(m.recentServers == recentBefore, "沒有加進最近的伺服器")
    check(m.host == "192.168.10.110" && m.port == 2222 && m.username == "tester" && m.password == "secret", "沒有改動連線表單的欄位")
    check(m.connection?.displayName == "這台 Mac（\(NSUserName())）", "displayName：\(m.connection?.displayName ?? "nil")")
    guard let shell = m.connection else { return }

    print("\n== 2. 拼塊管線在本機 zsh 執行")
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("vt-local-\(UUID().uuidString.prefix(6))")
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let file = dir.appendingPathComponent("my file.txt").path
    try? "a.b/c\naXb/c\nError one\nerror two\nok\n".write(toFile: file, atomically: true, encoding: .utf8)
    let pwn = dir.appendingPathComponent("PWN").path
    func out(_ blocks: [Block]) async -> String {
        guard let cmd = pipelineCommand(blocks) else { return "（指令為 nil）" }
        return (try? await shell.runCollecting(cmd).stdout) ?? "（執行失敗）"
    }
    let src = b(.readFile) { $0.path = file }
    check(await out([src, b(.search) { $0.text = "error" }]) == "Error one\nerror two\n", "讀取檔案（含空白的路徑）→ 搜尋 error")
    check(await out([src, b(.search) { $0.text = "error" }, b(.countLines)]).trimmingCharacters(in: .whitespaces) == "2\n", "搜尋 → 計算行數（BSD wc）")
    _ = await out([src, b(.search) { $0.text = "x'; touch \(pwn); '" }])
    check(!FileManager.default.fileExists(atPath: pwn), "搜尋字串注入不會執行指令")
    check(await out([src, b(.replace) { $0.text = "a.b/c"; $0.replacement = "&x" }, b(.head) { $0.count = 2 }]) == "&x\naXb/c\n", "取代特殊字元（BSD sed）")
    check(await out([src, b(.sort) { $0.reverse = true }, b(.head) { $0.count = 1 }]) == "ok\n", "排序由大到小 → 前 1 行")
    let docker = await out([b(.containerList) { $0.columns = [.name] }, b(.search) { $0.text = "vt-sshd" }])
    check(docker == "vt-sshd\n", "本機 docker 容器清單（登入 shell 找得到 docker）→ \(docker.debugDescription)")

    print("\n== 3. WorkspaceModel 用 LocalShell")
    let w = WorkspaceModel(connection: shell)
    await w.loadContainers()
    check(w.containers.contains("vt-sshd"), "loadContainers 取得 \(w.containers.count) 個容器")
    w.blocks = [src, b(.search) { $0.text = "error" }]
    w.run()
    for _ in 0..<100 where w.isRunning { try? await Task.sleep(for: .milliseconds(100)) }
    check(w.log.last?.output == "Error one\nerror two\n" && w.log.last?.exitCode == 0, "run() 輸出與結束碼 0")
    w.blocks = [b(.readFile) { $0.path = "/dev/urandom" }, b(.search) { $0.text = "vt-never-match-zz" }]
    w.run()
    try? await Task.sleep(for: .seconds(1))
    let before = pgrepCount("vt-never-match-zz")
    w.stop()
    try? await Task.sleep(for: .milliseconds(800))
    let after = pgrepCount("vt-never-match-zz")
    check(w.log.last?.stopped == true && !w.isRunning, "stop() → 已停止")
    check(before > 0 && after == 0, "停止後管線中的 grep 也結束（停止前 \(before) 個，停止後 \(after) 個）")
    w.blocks = [b(.readFile) { $0.path = dir.appendingPathComponent("沒有這個檔案").path }]
    w.run()
    for _ in 0..<50 where w.isRunning { try? await Task.sleep(for: .milliseconds(100)) }
    check(w.log.last?.exitCode == 1 && (w.log.last?.output ?? "").contains("No such file"), "stderr 與非 0 結束碼 → \(w.log.last?.exitCode.map { String($0) } ?? "nil")")

    print("\n== 4. 中斷連線")
    await m.disconnect()
    check(m.state == .disconnected && m.connection == nil, "disconnect → 回到未連線")
    try? FileManager.default.removeItem(at: dir)
    print(failures == 0 ? "\n全部通過（\(total) 項）" : "\n失敗 \(failures)/\(total) 項")
}
await run()
