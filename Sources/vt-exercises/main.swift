// 執行 linuxfun 練習題，驗證核心（之後也驗證拼塊）
// 用法：vt-exercises 8|9|10|11|12|13|14|15|16|17|18|19|20|21|23|24|25|26|27 [host port user password] [--trust] [--markdown 檔案]
// 只對測試用的 Linux 伺服器執行：練習會在家目錄建立目錄（不會刪除既有檔案）
import Foundation
import VisualTerminalCore
import VisualTerminalExercises

var args = Array(CommandLine.arguments.dropFirst())
@MainActor func flag(_ name: String) -> Bool {
    if let i = args.firstIndex(of: name) { args.remove(at: i); return true }
    return false
}
@MainActor func option(_ name: String) -> String? {
    guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
    let v = args[i + 1]; args.removeSubrange(i...i + 1); return v
}
let trust = flag("--trust"), markdown = option("--markdown")
let chapters = [8: chapter08, 9: chapter09, 10: chapter10, 11: chapter11, 12: chapter12, 13: chapter13, 14: chapter14, 15: chapter15, 16: chapter16, 17: chapter17, 18: chapter18, 19: chapter19, 20: chapter20, 21: chapter21, 23: chapter23, 24: chapter24, 25: chapter25, 26: chapter26, 27: chapter27]
guard let n = args.first.flatMap(Int.init), let chapter = chapters[n] else {
    print("用法：vt-exercises <章> [host port user password] [--trust] [--markdown 檔案]；可用的章：\(chapters.keys.sorted())")
    exit(2)
}
let host = args.count > 1 ? args[1] : "127.0.0.1"
let port = args.count > 2 ? Int(args[2]) ?? 22 : 2222
let user = args.count > 3 ? args[3] : "tester"
let pass = args.count > 4 ? args[4] : "tester"

if trust { try? KnownHosts().forget(host: host, port: port) }
let runner: any CommandRunner = try await SSHConnection.connect(host: host, port: port, username: user, password: pass) { info in
    if trust { return true }
    print("第一次連到 \(info.host)（\(info.fingerprint)）：加上 --trust 才會信任"); return false
}
print("第 \(chapter.number) 章 \(chapter.title)：\(runner.displayName)\n")
let reports: [ExerciseReport]
do {
reports = try await runChapter(chapter, on: runner) { r in
    print(r.passed ? "✅" : "❌", "\(r.exercise.label).", r.exercise.questionZh)
    for s in r.results {
        var line = "     $ \(s.step)"
        if let st = s.stack { line += "   → \(st.joined(separator: " "))" }
        if case .cd = s.step { line += "   → 目前位置 \(s.cwdAfter)" }
        print(line)
    }
    for f in r.failures { print("     ⚠️ \(f)") }
}
} catch {
    print("❌", error.localizedDescription)
    await runner.close()
    exit(1)
}
let passed = reports.filter(\.passed).count
print("\n結果：\(passed)/\(reports.count) 題通過")

if let markdown {
    var md = "| # | 題目 | 課本解答 | 實際執行的操作 | 結果 |\n|---|---|---|---|---|\n"
    for r in reports {
        // here document 有多行：每行各自用反引號包起來
        let ops = r.results.flatMap { "\($0.step)".split(separator: "\n").map { "`\($0)`".replacingOccurrences(of: "|", with: "\\|") } }.joined(separator: "<br>")
        let result = r.passed ? "✅" : "❌ " + r.failures.joined(separator: "；").replacingOccurrences(of: "|", with: "\\|")
        let note = r.exercise.note.map { "<br><sub>\($0.replacingOccurrences(of: "|", with: "\\|"))</sub>" } ?? ""
        let book = r.exercise.bookSolution.split(separator: "\n").map { "`" + $0.replacingOccurrences(of: "|", with: "\\|") + "`" }.joined(separator: "<br>")
        md += "| \(r.exercise.label) | \(r.exercise.questionZh)\(note) | \(book) | \(ops) | \(result) |\n"
    }
    try md.write(toFile: markdown, atomically: true, encoding: .utf8)
}
await runner.close()
exit(passed == reports.count ? 0 : 1)
