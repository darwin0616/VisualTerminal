請替 VisualTerminal 加上「目錄」與「說明」類的拼塊。這一步**只修改 `Blocks.swift`**（拼塊資料與指令組裝；只用 Foundation 與 VisualTerminalCore，不可 import SwiftUI）。畫面下一步再做。

唯一的例外：`PipelineEditorView.swift` 裡依 `block.kind` 顯示參數的 `switch` 原本列出全部 10 種，新增種類後會編譯失敗。請在那個 `switch` 的最後加上一行
`default: Text(block.kind.summary).foregroundStyle(.secondary)`，其他地方完全不要改。

驗收標準是 Linux 課本 *Linux Fundamentals* 第 8 章的 18 題練習，我會用程式逐字比對你組出的指令。

## 一、核心新增的 API（已寫好，不要自己實作）
```swift
// 模組 VisualTerminalCore
public enum DirectoryTarget: Sendable, Equatable {
    case home, parent, root, previous   // cd、cd ..、cd /、cd -
    case path(String)                   // 絕對、相對或 ~/… 路徑
}
// 路徑參數：和 quote 一樣安全，但保留開頭的 ~ 讓 shell 展開成家目錄
ShellQuote.path("~")        // → ~
ShellQuote.path("~/a b")    // → ~/'a b'
ShellQuote.path("/boot")    // → /boot
ShellQuote.path("my dir")   // → 'my dir'
```

## 二、BlockKind 新增 7 種（加在原本 10 種的後面，原本的不要改）
| case | title | 用途 |
|---|---|---|
| `currentDirectory` | 目前位置 | pwd |
| `listDirectory` | 列出目錄 | ls |
| `changeDirectory` | 切換目錄 | cd（不是指令，由工作區處理） |
| `directoryStack` | 目錄堆疊 | pushd / popd（不是指令，由工作區處理） |
| `makeDirectory` | 建立目錄 | mkdir（寫入） |
| `removeDirectory` | 刪除空目錄 | rmdir（寫入） |
| `manual` | 說明文件 | man / whatis / man -k / whereis |

每一種都要有 `symbol`（SF Symbol，自選）與 `summary`（一句中文說明）。

### 新的分類屬性（加在 BlockKind）
```swift
enum BlockCategory: String, CaseIterable, Identifiable, Sendable {
    case source, filter, directory, help
    var id: String { rawValue }
    var title: String   // 資料來源、過濾與處理、目錄、說明
}
var category: BlockCategory
// containerList、containerLogs、readFile → .source
// search、replace、head、tail、countLines、sort、unique → .filter
// currentDirectory、listDirectory、changeDirectory、directoryStack、makeDirectory、removeDirectory → .directory
// manual → .help

var isSource: Bool       // 必須放在第一塊的拼塊：原本 3 種 + currentDirectory、listDirectory、makeDirectory、removeDirectory、manual
var isNavigation: Bool   // changeDirectory、directoryStack：改變「目前位置」，不是 shell 指令，只能單獨使用
var isWrite: Bool        // makeDirectory、removeDirectory：會修改伺服器上的檔案，執行前要確認，只能單獨使用
```
注意：`isNavigation` 的兩種**不是** source（`isSource == false`），也不是 filter。

## 三、Block 新增欄位（原本的欄位不要改）
```swift
var paths: [String] = [""]          // 列出目錄：一或多個路徑（空字串會被忽略）
var showAll = false                 // 列出目錄：包含隱藏檔（-a）
var longFormat = false              // 列出目錄：詳細資料（-l）
var humanSizes = false              // 列出目錄：易讀的檔案大小（-h）
var target: DirectoryTargetKind = .path   // 切換目錄的目標；.path 時使用原本的 path 欄位
var createParents = false           // 建立目錄／刪除空目錄：-p
var stackAction: StackAction = .push      // 目錄堆疊：push 使用 path 欄位；pop 不需要參數
var topic = ""                      // 說明文件：指令或檔案名稱，例如 bash、passwd
var manualMode: ManualMode = .full  // 說明文件的模式
var section = 0                     // 說明文件：man 的章節 1～9；0 表示不指定

enum DirectoryTargetKind: String, CaseIterable, Identifiable, Sendable {
    case home, parent, root, previous, path
    var id: String { rawValue }
    var title: String   // 家目錄、上一層、根目錄、上一個位置、指定路徑
}
enum StackAction: String, CaseIterable, Identifiable, Sendable {
    case push, pop
    var id: String { rawValue }
    var title: String   // 推入並切換（pushd）、取出並返回（popd）
}
enum ManualMode: String, CaseIterable, Identifiable, Sendable {
    case full, summary, keyword, location
    var id: String { rawValue }
    var title: String   // 完整說明（man）、一行簡介（whatis）、關鍵字搜尋（man -k）、檔案位置（whereis）
}
```

## 四、指令組裝規則（必須逐字照做）
以下 `p(x)` 代表 `ShellQuote.path(x)`、`q(x)` 代表 `ShellQuote.quote(x)`；路徑與 topic 一律先去掉頭尾空白，去掉後為空字串就當成沒填。

**currentDirectory**：`pwd`

**listDirectory**：
- 選項：依 **a、l、h 的順序**把有勾選的字母合成一個參數，例如只勾 l → `-l`；勾 a 和 l → `-al`；勾 l 和 h → `-lh`；都沒勾就沒有這個參數。
- 路徑：`paths` 中非空的項目依序用 `p()` 處理，以空白分隔。
- 只要有任何一個路徑以 `-` 開頭，就在路徑前面加上 `--`。
- 組合：`ls`、`ls -l`、`ls /etc`、`ls /bin /sbin`、`ls ~`、`ls -al ~`、`ls -lh /boot`、`ls -- -weird`。沒有路徑時表示列出目前位置。

**makeDirectory**：path 必填，否則 nil。`mkdir` ＋（createParents 時 ` -p`）＋（path 以 `-` 開頭時 ` --`）＋ 空白 ＋ `p(path)`。例：`mkdir ~/testdir`、`mkdir -p ~/dir1/dir2/dir3`。

**removeDirectory**：同上，指令名稱是 `rmdir`。例：`rmdir ~/testdir`、`rmdir -p a/b`。

**manual**：topic 必填，否則 nil。
- full：`MANPAGER=cat MANWIDTH=80 man` ＋（section 在 1～9 時 ` 數字`）＋ 空白 ＋ `q(topic)` ＋ ` | col -bx`
  例：`MANPAGER=cat MANWIDTH=80 man bash | col -bx`、`MANPAGER=cat MANWIDTH=80 man 5 passwd | col -bx`
- summary：`whatis ` ＋ `q(topic)`
- keyword：`man -k ` ＋ `q(topic)`
- location：`whereis -m ` ＋ `q(topic)`

**changeDirectory、directoryStack**：`command` 一律回傳 nil。改用下面兩個屬性：
```swift
enum DirectoryAction: Equatable, Sendable {
    case cd(DirectoryTarget)
    case pushd(String)     // 去掉頭尾空白後的路徑（原樣，不加引號）
    case popd
}
var directoryAction: DirectoryAction? { get }
// changeDirectory：target 為 home/parent/root/previous → .cd(.home) 等；target 為 path → path 非空時 .cd(.path(去空白後的 path))，否則 nil
// directoryStack：push → path 非空時 .pushd(path)，否則 nil；pop → .popd
// 其他種類 → nil

var displayCommand: String? { get }   // 顯示給使用者學習用的等效指令
// 一般拼塊：等於 command
// cd：home → "cd"、parent → "cd .."、root → "cd /"、previous → "cd -"、path → "cd " + p(path)
// pushd → "pushd " + p(path)、popd → "popd"
// 參數不完整 → nil
```

## 五、整條管線
```swift
/// 一般指令（交給 shell 執行）：
/// - 第一塊必須 isSource，其餘每一塊都必須是 .filter 類（不可再出現 source、navigation）
/// - 第一塊是 isWrite 時，管線只能有這一塊（寫入拼塊後面不可接過濾）
/// - 每一塊的 command 都不是 nil
/// 符合才回傳用 " | " 連接的結果，否則 nil。
func pipelineCommand(_ blocks: [Block]) -> String?

/// 目錄操作：只有一塊、且是 isNavigation、且 directoryAction 不是 nil 時回傳該動作，否則 nil。
func pipelineAction(_ blocks: [Block]) -> DirectoryAction?

/// 顯示用：管線是目錄操作時回傳那一塊的 displayCommand，否則回傳 pipelineCommand(blocks)
func pipelineDisplay(_ blocks: [Block]) -> String?
```

## 六、對照：第 8 章練習要組得出來的指令
| 題 | 拼塊 | 結果 |
|---|---|---|
| 1 | 目前位置 | `pwd` |
| 2、4 | 切換目錄（指定路徑 /etc、/boot/grub） | `.cd(.path("/etc"))`，顯示 `cd /etc` |
| 3、5、6 | 切換目錄（家目錄、上一層、根目錄） | `.cd(.home)`／`.cd(.parent)`／`.cd(.root)` |
| 7、8 | 列出目錄（不填路徑；第 8 題勾詳細） | `ls`、`ls -l` |
| 9～13 | 列出目錄 | `ls /etc`、`ls /bin /sbin`、`ls ~`、`ls -al ~`、`ls -lh /boot` |
| 14、16 | 建立目錄 | `mkdir ~/testdir`、`mkdir -p ~/dir1/dir2/dir3` |
| 17 | 刪除空目錄 | `rmdir ~/testdir` |
| 18 | 目錄堆疊；說明文件 → 搜尋（不分大小寫關閉） | `.pushd("/lib")`、`.popd`；`MANPAGER=cat MANWIDTH=80 man bash \| col -bx \| grep -F -- pushd` |

請輸出完整的 `Blocks.swift` 與 `PipelineEditorView.swift`，每個檔案前一行寫 `// File: 檔名.swift`。

【目前專案的檔案】
```swift
// File: BlockPaletteView.swift
// File: BlockPaletteView.swift
import SwiftUI

struct BlockPaletteView: View {
    let model: WorkspaceModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            paletteSection(title: "資料來源", kinds: BlockKind.allCases.filter(\.isSource))
            paletteSection(title: "過濾與處理", kinds: BlockKind.allCases.filter { !$0.isSource })
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private func paletteSection(title: String, kinds: [BlockKind]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
            ForEach(kinds) { kind in
                Button {
                    model.add(kind)
                } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: kind.symbol)
                            .frame(width: 20)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(kind.title)
                                .font(.callout.weight(.medium))
                            Text(kind.summary)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(6)
                    .background(Color(nsColor: .textBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
```

```swift
// File: Blocks.swift
// File: Blocks.swift
import Foundation
import VisualTerminalCore

enum BlockKind: String, CaseIterable, Identifiable, Sendable {
    case containerList, containerLogs, readFile
    case search, replace, head, tail, countLines, sort, unique

    var id: String { rawValue }

    var isSource: Bool {
        switch self {
        case .containerList, .containerLogs, .readFile: return true
        default: return false
        }
    }

    var title: String {
        switch self {
        case .containerList: return "容器清單"
        case .containerLogs: return "容器日誌"
        case .readFile: return "讀取檔案"
        case .search: return "搜尋"
        case .replace: return "取代"
        case .head: return "前幾行"
        case .tail: return "後幾行"
        case .countLines: return "計算行數"
        case .sort: return "排序"
        case .unique: return "去除重複"
        }
    }

    var symbol: String {
        switch self {
        case .containerList: return "shippingbox"
        case .containerLogs: return "doc.text"
        case .readFile: return "folder"
        case .search: return "magnifyingglass"
        case .replace: return "text.badge.checkmark"
        case .head: return "arrow.up.to.line"
        case .tail: return "arrow.down.to.line"
        case .countLines: return "number"
        case .sort: return "arrow.up.arrow.down"
        case .unique: return "list.remove"
        }
    }

    var summary: String {
        switch self {
        case .containerList: return "列出伺服器上的 docker 容器"
        case .containerLogs: return "讀取指定容器的日誌"
        case .readFile: return "讀取伺服器上的檔案內容"
        case .search: return "篩選含有（或不含）指定文字的行"
        case .replace: return "把文字取代成另一段文字"
        case .head: return "只保留前幾行"
        case .tail: return "只保留後幾行"
        case .countLines: return "計算輸出的行數"
        case .sort: return "依字母或數字排序"
        case .unique: return "去除重複的行"
        }
    }
}

enum ContainerColumn: String, CaseIterable, Identifiable, Sendable {
    case name, image, status, ports

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name: return "名稱"
        case .image: return "映像"
        case .status: return "狀態"
        case .ports: return "Port"
        }
    }

    var template: String {
        switch self {
        case .name: return "{{.Names}}"
        case .image: return "{{.Image}}"
        case .status: return "{{.Status}}"
        case .ports: return "{{.Ports}}"
        }
    }
}

struct Block: Identifiable, Equatable, Sendable {
    let id: UUID
    var kind: BlockKind
    var includeStopped = true
    var columns: [ContainerColumn] = [.name, .status]
    var container = ""
    var path = ""
    var text = ""
    var replacement = ""
    var ignoreCase = true
    var invert = false
    var useRegex = false
    var count = 10
    var reverse = false
    var numeric = false

    init(kind: BlockKind) {
        self.id = UUID()
        self.kind = kind
        if kind == .containerLogs {
            self.count = 100
        }
    }

    var command: String? {
        switch kind {
        case .containerList:
            guard !columns.isEmpty else { return nil }
            let ordered = ContainerColumn.allCases.filter { columns.contains($0) }
            let format = ordered.map(\.template).joined(separator: "\\t")
            var cmd = "docker ps"
            if includeStopped { cmd += " -a" }
            cmd += " --format " + ShellQuote.quote(format)
            return cmd
        case .containerLogs:
            let c = container.trimmingCharacters(in: .whitespaces)
            guard !c.isEmpty, count >= 1 else { return nil }
            return "docker logs --tail \(count) " + ShellQuote.quote(c) + " 2>&1"
        case .readFile:
            let p = path.trimmingCharacters(in: .whitespaces)
            guard !p.isEmpty else { return nil }
            if p.hasPrefix("~/") {
                let rest = String(p.dropFirst(2))
                return "cat ~/" + ShellQuote.quote(rest)
            }
            return "cat " + ShellQuote.quote(p)
        case .search:
            guard !text.isEmpty else { return nil }
            var cmd = "grep"
            if ignoreCase { cmd += " -i" }
            if invert { cmd += " -v" }
            cmd += useRegex ? " -E" : " -F"
            cmd += " -- " + ShellQuote.quote(text)
            return cmd
        case .replace:
            guard !text.isEmpty else { return nil }
            let pattern = "s/" + escapeFind(text) + "/" + escapeReplacement(replacement) + "/g"
            return "sed " + ShellQuote.quote(pattern)
        case .head:
            guard count >= 1 else { return nil }
            return "head -n \(count)"
        case .tail:
            guard count >= 1 else { return nil }
            return "tail -n \(count)"
        case .countLines:
            return "wc -l"
        case .sort:
            var cmd = "sort"
            if reverse { cmd += " -r" }
            if numeric { cmd += " -n" }
            return cmd
        case .unique:
            return "sort -u"
        }
    }
}

func escapeFind(_ s: String) -> String {
    var result = ""
    for ch in s {
        if "\\/.*[]^$".contains(ch) {
            result.append("\\")
        }
        result.append(ch)
    }
    return result
}

func escapeReplacement(_ s: String) -> String {
    var result = ""
    for ch in s {
        if ch == "\\" || ch == "/" || ch == "&" {
            result.append("\\")
        }
        result.append(ch)
    }
    return result
}

func pipelineCommand(_ blocks: [Block]) -> String? {
    guard let first = blocks.first, first.kind.isSource else { return nil }
    guard blocks.dropFirst().allSatisfy({ !$0.kind.isSource }) else { return nil }
    var commands: [String] = []
    for block in blocks {
        guard let cmd = block.command else { return nil }
        commands.append(cmd)
    }
    return commands.joined(separator: " | ")
}
```

```swift
// File: ConnectView.swift
// File: ConnectView.swift
import SwiftUI
import VisualTerminalCore

struct ConnectView: View {
    @Environment(SessionModel.self) private var session

    var body: some View {
        VStack(spacing: 16) {
            Text("連線到伺服器")
                .font(.title2.bold())

            Form {
                Section("連線資訊") {
                    TextField("主機（IP 或網域）", text: Bindable(session).host)
                    TextField("Port", text: Binding(
                        get: { String(session.port) },
                        set: { session.port = Int(toHalfWidth($0).filter(\.isNumber)) ?? 0 }
                    ))
                    .frame(maxWidth: 120)
                    TextField("帳號", text: Bindable(session).username)
                    SecureField("密碼", text: Bindable(session).password)
                }
            }
            .formStyle(.grouped)
            .frame(maxWidth: 420)

            if let errorMessage = session.errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
                    .font(.callout)
            }

            Button(action: { Task { await session.connect() } }) {
                if session.state == .connecting {
                    ProgressView()
                        .controlSize(.small)
                        .frame(width: 80)
                } else {
                    Text("連線")
                }
            }
            .disabled(!session.canConnect)
            .keyboardShortcut(.return, modifiers: [])

            VStack(alignment: .leading, spacing: 6) {
                Text("這台 Mac")
                    .font(.headline)
                Button(action: { session.connectLocal() }) {
                    HStack {
                        Image(systemName: "desktopcomputer")
                        Text("在這台 Mac 上執行（zsh）")
                        Spacer()
                        Text("不需要密碼")
                            .foregroundStyle(.secondary)
                            .font(.caption)
                    }
                    .frame(maxWidth: 420, alignment: .leading)
                }
                .buttonStyle(.borderless)
                .disabled(session.state == .connecting)
                .accessibilityIdentifier("localMacButton")
            }

            if !session.recentServers.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("最近的伺服器")
                        .font(.headline)
                    ForEach(session.recentServers, id: \.self) { server in
                        Button(action: {
                            session.host = server.host
                            session.port = server.port
                            session.username = server.username
                            session.password = ""
                        }) {
                            HStack {
                                Text("\(server.username)@\(server.host)")
                                Spacer()
                                Text(verbatim: ":\(server.port)")
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: 420, alignment: .leading)
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }

            Spacer()
        }
        .padding()
        .onSubmit {
            if session.canConnect { Task { await session.connect() } }
        }
        .alert("第一次連到這台伺服器", isPresented: Binding(
            get: { session.pendingHostKey != nil },
            set: { _ in }
        )) {
            Button("信任並連線") { session.answerHostKey(trust: true) }
            Button("取消", role: .cancel) { session.answerHostKey(trust: false) }
        } message: {
            if let info = session.pendingHostKey {
                Text("""
                主機：\(info.host):\(String(info.port))
                金鑰類型：\(info.keyType)
                指紋：\(info.fingerprint)

                請確認指紋與伺服器管理員提供的相同。
                """)
            }
        }
    }
}
```

```swift
// File: ConnectedView.swift
// File: ConnectedView.swift
// 已由 WorkspaceView 取代
```

```swift
// File: OutputLogView.swift
// File: OutputLogView.swift
import SwiftUI

struct OutputLogView: View {
    let model: WorkspaceModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("輸出紀錄")
                    .font(.headline)
                Spacer()
                Button("清除紀錄") { model.clearLog() }
                    .disabled(model.log.isEmpty)
            }

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if model.log.isEmpty {
                            Text("尚無輸出紀錄")
                                .foregroundStyle(.secondary)
                                .padding(.top, 20)
                        }
                        ForEach(model.log) { entry in
                            LogEntryView(entry: entry)
                                .id(entry.id)
                        }
                    }
                    .padding()
                }
                .onChange(of: model.log.last?.output) { _, _ in
                    if let last = model.log.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
        }
        .padding()
        .background(Color(red: 0.13, green: 0.13, blue: 0.15))
        .foregroundStyle(.white)
    }
}

private struct LogEntryView: View {
    let entry: LogEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("$ " + entry.command)
                .font(.system(.callout, design: .monospaced))
                .foregroundStyle(.green)
            if !entry.output.isEmpty {
                Text(entry.output)
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 6) {
                if entry.running {
                    ProgressView()
                        .controlSize(.small)
                    Text("執行中…")
                } else if entry.stopped {
                    Text("已停止")
                } else if let code = entry.exitCode {
                    Text("結束碼 " + String(code))
                } else {
                    Text("已結束")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}
```

```swift
// File: PipelineEditorView.swift
// File: PipelineEditorView.swift
import SwiftUI

struct PipelineEditorView: View {
    let model: WorkspaceModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(Array(model.blocks.enumerated()), id: \.element.id) { index, block in
                        BlockCard(block: block, index: index, model: model)
                        if index < model.blocks.count - 1 {
                            Image(systemName: "arrow.down")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            Divider()

            HStack(alignment: .center, spacing: 12) {
                Text(model.command ?? "請完成拼塊設定")
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .foregroundStyle(model.command == nil ? .secondary : .primary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if model.isRunning {
                    Button("停止") { model.stop() }
                        .keyboardShortcut(.return, modifiers: [.command])
                } else {
                    Button("執行") { model.run() }
                        .keyboardShortcut(.return, modifiers: [.command])
                        .disabled(model.command == nil)
                }
            }
        }
        .padding()
    }
}

private struct BlockCard: View {
    let block: Block
    let index: Int
    let model: WorkspaceModel

    private func setField<T>(_ keyPath: WritableKeyPath<Block, T>, _ value: T) {
        guard let i = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[i][keyPath: keyPath] = value
    }

    private func binding<T>(_ keyPath: WritableKeyPath<Block, T>) -> Binding<T> {
        Binding(
            get: { model.blocks.first(where: { $0.id == block.id })?[keyPath: keyPath] ?? block[keyPath: keyPath] },
            set: { setField(keyPath, $0) }
        )
    }

    private func setColumns(_ cols: [ContainerColumn]) {
        guard let i = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[i].columns = cols
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: block.kind.symbol)
                Text(block.kind.title)
                    .font(.headline)
                Spacer()
                if !block.kind.isSource {
                    Button { model.move(block.id, up: true) } label: {
                        Image(systemName: "chevron.up")
                    }
                    .disabled(index <= 1)
                    .help("上移")
                    Button { model.move(block.id, up: false) } label: {
                        Image(systemName: "chevron.down")
                    }
                    .disabled(index >= model.blocks.count - 1)
                    .help("下移")
                }
                Button(role: .destructive) { model.remove(block.id) } label: {
                    Image(systemName: "trash")
                }
                .help("刪除")
            }

            controls
        }
        .padding(10)
        .background(Color(nsColor: .textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    @ViewBuilder
    private var controls: some View {
        switch block.kind {
        case .containerList:
            Toggle("包含已停止的容器", isOn: binding(\.includeStopped))
            HStack(spacing: 12) {
                ForEach(ContainerColumn.allCases) { col in
                    Toggle(col.title, isOn: Binding(
                        get: { block.columns.contains(col) },
                        set: { on in
                            var cols = block.columns
                            if on {
                                if !cols.contains(col) { cols.append(col) }
                            } else {
                                cols.removeAll { $0 == col }
                            }
                            setColumns(cols)
                        }
                    ))
                }
            }
        case .containerLogs:
            HStack {
                Picker("容器", selection: binding(\.container)) {
                    Text("選擇容器").tag("")
                    ForEach(model.containers, id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
                .frame(maxWidth: 260)
                Button {
                    Task { await model.loadContainers() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .help("重新整理容器清單")
            }
            Stepper("行數：\(block.count)", value: binding(\.count), in: 1...10000)
        case .readFile:
            TextField("檔案路徑（例如 ~/logs/app.log）", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
        case .search:
            TextField("要找的文字", text: binding(\.text))
                .textFieldStyle(.roundedBorder)
            Toggle("不分大小寫", isOn: binding(\.ignoreCase))
            Toggle("排除含有的行", isOn: binding(\.invert))
            Toggle("使用正規表示式", isOn: binding(\.useRegex))
        case .replace:
            TextField("找", text: binding(\.text))
                .textFieldStyle(.roundedBorder)
            TextField("取代成", text: binding(\.replacement))
                .textFieldStyle(.roundedBorder)
        case .head, .tail:
            Stepper("行數：\(block.count)", value: binding(\.count), in: 1...10000)
        case .sort:
            Toggle("由大到小", isOn: binding(\.reverse))
            Toggle("依數字大小", isOn: binding(\.numeric))
        case .countLines, .unique:
            Text(block.kind.summary)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
```

```swift
// File: RootView.swift
// File: RootView.swift
import SwiftUI

struct RootView: View {
    @Environment(SessionModel.self) private var session

    var body: some View {
        Group {
            switch session.state {
            case .connected:
                WorkspaceView()
            default:
                ConnectView()
            }
        }
        .frame(minWidth: 600, minHeight: 400)
    }
}
```

```swift
// File: SessionModel.swift
// File: SessionModel.swift
import Foundation
import VisualTerminalCore

func toHalfWidth(_ s: String) -> String {
    var result = ""
    result.reserveCapacity(s.count)
    for ch in s {
        let scalar = ch.unicodeScalars.first!
        if scalar.value >= 0xFF01 && scalar.value <= 0xFF5E {
            result.unicodeScalars.append(UnicodeScalar(scalar.value - 0xFEE0)!)
        } else if scalar.value == 0x3000 {
            result.append(" ")
        } else {
            result.append(ch)
        }
    }
    return result
}

struct RecentServer: Codable, Equatable, Hashable, Sendable {
    var host: String
    var port: Int
    var username: String
}

@MainActor
@Observable
final class SessionModel {
    enum State: Equatable {
        case disconnected, connecting, connected
    }

    var state: State = .disconnected
    var host = ""
    var port = 22
    var username = ""
    var password = ""
    var errorMessage: String?
    var pendingHostKey: HostKeyInfo?
    var connection: (any CommandRunner)?
    var recentServers: [RecentServer] = []

    private var hostKeyContinuation: CheckedContinuation<Bool, Never>?
    private static let recentServersKey = "recentServers"

    init() {
        loadRecentServers()
    }

    var canConnect: Bool {
        !host.trimmingCharacters(in: .whitespaces).isEmpty
            && !username.trimmingCharacters(in: .whitespaces).isEmpty
            && !password.isEmpty
            && port > 0 && port <= 65535
            && state != .connecting
    }

    func connect() async {
        guard state != .connecting else { return }
        state = .connecting
        errorMessage = nil

        let cleanHost = toHalfWidth(host).trimmingCharacters(in: .whitespaces)
        let cleanUsername = toHalfWidth(username).trimmingCharacters(in: .whitespaces)

        do {
            let conn = try await SSHConnection.connect(
                host: cleanHost,
                port: port,
                username: cleanUsername,
                password: password,
                onUnknownHost: { [weak self] info in
                    guard let self else { return false }
                    await MainActor.run { self.pendingHostKey = info }
                    return await withCheckedContinuation { cont in
                        Task { @MainActor in self.hostKeyContinuation = cont }
                    }
                }
            )
            connection = conn
            state = .connected
            addRecentServer(RecentServer(host: cleanHost,
                                         port: port,
                                         username: cleanUsername))
            password = ""
        } catch {
            state = .disconnected
            errorMessage = error.localizedDescription
        }
    }

    func connectLocal() {
        guard state != .connecting else { return }
        connection = LocalShell()
        errorMessage = nil
        state = .connected
    }

    func answerHostKey(trust: Bool) {
        pendingHostKey = nil
        hostKeyContinuation?.resume(returning: trust)
        hostKeyContinuation = nil
    }

    func disconnect() async {
        await connection?.close()
        connection = nil
        state = .disconnected
    }

    private func addRecentServer(_ server: RecentServer) {
        recentServers.removeAll { $0 == server }
        recentServers.insert(server, at: 0)
        if recentServers.count > 5 {
            recentServers = Array(recentServers.prefix(5))
        }
        saveRecentServers()
    }

    private func loadRecentServers() {
        guard let data = UserDefaults.standard.data(forKey: Self.recentServersKey),
              let list = try? JSONDecoder().decode([RecentServer].self, from: data) else { return }
        recentServers = list
    }

    private func saveRecentServers() {
        if let data = try? JSONEncoder().encode(recentServers) {
            UserDefaults.standard.set(data, forKey: Self.recentServersKey)
        }
    }
}
```

```swift
// File: VisualTerminalApp.swift
// File: VisualTerminalApp.swift
import SwiftUI

@main
struct VisualTerminalApp: App {
    @State private var session = SessionModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
        }
        .defaultSize(width: 900, height: 600)
    }
}
```

```swift
// File: WorkspaceModel.swift
// File: WorkspaceModel.swift
import Foundation
import VisualTerminalCore

struct LogEntry: Identifiable {
    let id: UUID
    let command: String
    let startedAt: Date
    var output: String = ""
    var exitCode: Int32?
    var stopped = false
    var running = true

    init(command: String) {
        self.id = UUID()
        self.command = command
        self.startedAt = Date()
    }
}

@MainActor
@Observable
final class WorkspaceModel {
    private let connection: any CommandRunner
    var blocks: [Block] = [Block(kind: .containerList)]
    var containers: [String] = []
    var log: [LogEntry] = []
    var isRunning = false

    private var runTask: Task<Void, Never>?

    init(connection: any CommandRunner) {
        self.connection = connection
    }

    var command: String? {
        pipelineCommand(blocks)
    }

    func add(_ kind: BlockKind) {
        let block = Block(kind: kind)
        if kind.isSource {
            if blocks.first?.kind.isSource == true {
                blocks[0] = block
            } else {
                blocks.insert(block, at: 0)
            }
        } else {
            blocks.append(block)
        }
    }

    func remove(_ id: UUID) {
        blocks.removeAll { $0.id == id }
    }

    func move(_ id: UUID, up: Bool) {
        guard let index = blocks.firstIndex(where: { $0.id == id }) else { return }
        let target = up ? index - 1 : index + 1
        guard target >= 1, target < blocks.count else { return }
        blocks.swapAt(index, target)
    }

    func loadContainers() async {
        do {
            let (out, _, _) = try await connection.runCollecting("docker ps -a --format '{{.Names}}'")
            containers = out.split(separator: "\n").map { String($0) }.filter { !$0.isEmpty }
        } catch {
            containers = []
        }
    }

    func run() {
        guard let cmd = command, !isRunning else { return }
        let entry = LogEntry(command: cmd)
        log.append(entry)
        let entryID = entry.id
        isRunning = true

        runTask = Task { [weak self] in
            guard let self else { return }
            do {
                for try await event in self.connection.run(cmd) {
                    if Task.isCancelled { break }
                    switch event {
                    case .stdout(let text), .stderr(let text):
                        self.appendOutput(text, to: entryID)
                    case .exit(let code):
                        self.setExitCode(code, for: entryID)
                    }
                }
            } catch {
                if !Task.isCancelled {
                    self.appendOutput("\n執行失敗：" + error.localizedDescription, to: entryID)
                }
            }
            self.finish(entryID)
        }
    }

    func stop() {
        runTask?.cancel()
        runTask = nil
        if let idx = log.lastIndex(where: { $0.running }) {
            log[idx].stopped = true
            log[idx].running = false
        }
        isRunning = false
    }

    func clearLog() {
        log.removeAll()
    }

    private func appendOutput(_ text: String, to id: UUID) {
        guard let idx = log.firstIndex(where: { $0.id == id }) else { return }
        let current = log[idx].output
        if current.count >= 200_000 {
            if !current.hasSuffix("…（輸出過長，已截斷）") {
                log[idx].output = current + "…（輸出過長，已截斷）"
            }
            return
        }
        log[idx].output += text
        if log[idx].output.count > 200_000 {
            log[idx].output = String(log[idx].output.prefix(200_000)) + "…（輸出過長，已截斷）"
        }
    }

    private func setExitCode(_ code: Int32, for id: UUID) {
        guard let idx = log.firstIndex(where: { $0.id == id }) else { return }
        log[idx].exitCode = code
    }

    private func finish(_ id: UUID) {
        guard let idx = log.firstIndex(where: { $0.id == id }) else { return }
        log[idx].running = false
        isRunning = false
        runTask = nil
    }
}
```

```swift
// File: WorkspaceView.swift
// File: WorkspaceView.swift
import SwiftUI
import VisualTerminalCore

struct WorkspaceView: View {
    @Environment(SessionModel.self) private var session
    @State private var model: WorkspaceModel?

    var body: some View {
        Group {
            if let model {
                HSplitView {
                    BlockPaletteView(model: model)
                        .frame(minWidth: 200, idealWidth: 220, maxWidth: 260)
                    VSplitView {
                        PipelineEditorView(model: model)
                        OutputLogView(model: model)
                    }
                }
                .padding()
            } else {
                ProgressView()
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                HStack(spacing: 6) {
                    Image(systemName: session.connection is LocalShell ? "desktopcomputer" : "network")
                    Text("已連線：\(session.connection?.displayName ?? "")")
                        .font(.headline)
                }
            }
            ToolbarItem(placement: .automatic) {
                Button("中斷連線") {
                    Task {
                        if model?.isRunning == true { model?.stop() }
                        await session.disconnect()
                    }
                }
                .accessibilityIdentifier("disconnectButton")
            }
        }
        .onAppear {
            if model == nil, let conn = session.connection {
                let m = WorkspaceModel(connection: conn)
                model = m
                Task { await m.loadContainers() }
            }
        }
    }
}
```

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。