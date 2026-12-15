前四步完成了 4 種新拼塊（拆解參數、指令類型、別名、顯示展開）的宣告、指令與工作區。這一步做它們的**參數畫面**，並替「輸入文字」「刪除」加上新選項的開關。**只修改 `BlockControls.swift`**（`extension BlockCard` 裡的 `controls`），其他檔案都不要動，也不要輸出。

原本其他拼塊的畫面一律**保持原樣**。

## 可以使用的 API（已完成，不要修改）
```swift
// BlockCard（BlockCard.swift）
let block: Block
let model: WorkspaceModel
func binding<T>(_ keyPath: WritableKeyPath<Block, T>) -> Binding<T>
func setField<T>(_ keyPath: WritableKeyPath<Block, T>, _ value: T)
func pathList(_ placeholder: String, addTitle: String = "加入路徑") -> some View   // 編輯 block.paths
// Block 的欄位
text, noNewline, interpretEscapes, useBinEcho, interactive, force, recursive
commandTypeMode: CommandTypeMode   // .type .all .which，有 title、CaseIterable
aliasMode: AliasMode               // .list .query .define .remove .run，有 title、CaseIterable
aliasName, aliasValue: String
traceOn: Bool
// WorkspaceModel
model.aliases: [ShellAlias]        // ShellAlias 有 name、value、definition（"alias city='echo Antwerp'"）
model.trace: Bool
```

## 一、拿掉暫時的 default
`switch block.kind` 最後有一段暫時的 `default: EmptyView()`（上面有註解），把它和註解刪掉，改成下面 4 種新拼塊的分支（`switch` 要列出全部 33 種）。

## 二、修改 2 種現有拼塊

### 1. `.text`：在原本的說明文字（「一行會用 echo；…」）下面加 3 個開關
```swift
Toggle("不換行（-n）", isOn: binding(\.noNewline))
Toggle("解讀 \\t（tab）與 \\n（換行）（-e）", isOn: binding(\.interpretEscapes))
Toggle("使用 /bin/echo 程式（不是 shell 內建的 echo）", isOn: binding(\.useBinEcho))
```
3 個開關都加 `.disabled(block.text.trimmingCharacters(in: .newlines).contains("\n"))`（多行文字用 cat，選項沒有作用）。

### 2. `.remove`：逐一詢問（-i）和不詢問（-f）只能選一個
- 在「包含目錄與裡面的所有檔案（-r）」的下一行加：
```swift
Toggle("逐一詢問（-i）：執行時在輸出紀錄下方回答 y 或 n", isOn: Binding(
    get: { block.interactive },
    set: { on in
        setField(\.interactive, on)
        if on { setField(\.force, false) }
    }
))
```
- 原本的「不詢問、忽略不存在的檔案（-f）」改成同樣的寫法：開啟時把 `interactive` 設成 false。

## 三、4 種新拼塊

### 1. `.splitArguments`（拆解參數）
- `TextField("參數，例如 'file 42.txt' \"file 33.txt\" a\\ b", text: binding(\.text))`，`.textFieldStyle(.roundedBorder)`、`.font(.system(.body, design: .monospaced))`、`.accessibilityIdentifier("argumentsField")`。
- 說明（`.font(.caption)`、`.foregroundStyle(.secondary)`）：「照你在指令後面打的樣子填寫，引號、反斜線都照原樣。每個參數會顯示成一行 [ ]，行數就是參數的個數。不能包含 ; | & < > ` $(（不會執行其他指令）。」

### 2. `.commandType`（指令類型）
- `Picker("查詢", selection: binding(\.commandTypeMode))`，`ForEach(CommandTypeMode.allCases)` 顯示 `title`，`.pickerStyle(.segmented)`。
- `pathList("指令名稱，例如 tac、echo、passwd", addTitle: "加入指令")`
- 說明（caption、secondary）：「type 顯示是內建指令、別名還是程式；type -a 列出所有同名的指令（排在前面的會被執行）；which 只找程式的位置。」

### 3. `.alias`（別名）
- `Picker("操作", selection: binding(\.aliasMode))`，`ForEach(AliasMode.allCases)` 顯示 `title`，`.pickerStyle(.segmented)`。
- 依 `block.aliasMode`：
  - `.list`：說明「列出目前所有的別名（alias）。」
  - `.query`：`TextField("別名名稱，例如 rm", text: binding(\.aliasName))`
  - `.define`：`TextField("名稱，例如 city", text: binding(\.aliasName))`（`.accessibilityIdentifier("aliasNameField")`）與 `TextField("內容，例如 echo Antwerp", text: binding(\.aliasValue))`（`.accessibilityIdentifier("aliasValueField")`）；說明「建立後，這個分頁之後執行的指令都會使用這個別名（中斷連線後消失）。」
  - `.remove`、`.run`：`model.aliases` 是空的時候顯示說明「目前沒有別名，請先建立。」；否則 `Picker("別名", selection: binding(\.aliasName))`，第一個選項 `Text("請選擇").tag("")`，接著 `ForEach(model.aliases, id: \.name) { Text($0.name).tag($0.name) }`。
- 所有 TextField 都用 `.textFieldStyle(.roundedBorder)`；說明都用 caption、secondary。
- 最後（所有模式都顯示）：`model.aliases` 不是空的時候，顯示 `Text("目前的別名").font(.caption)`，下面每個別名一行 `Text(alias.definition)`，`.font(.system(.caption, design: .monospaced))`。

### 4. `.traceExpansion`（顯示展開）
- `Picker("設定", selection: binding(\.traceOn))`，兩個選項 `Text("開啟（set -x）").tag(true)`、`Text("關閉（set +x）").tag(false)`，`.pickerStyle(.segmented)`。
- 說明（caption、secondary）：「目前：\(model.trace ? "開啟" : "關閉")。開啟後，每個指令執行前會先顯示 shell 展開後真正執行的指令（+ 開頭的行），例如別名會換成它的內容。」

請輸出完整的 `BlockControls.swift`，前一行寫 `// File: BlockControls.swift`。

【目前專案的檔案】
```swift
// File: BlockCard.swift
// File: BlockCard.swift
// 管線中的一張拼塊卡片：標題列（名稱、寫入標籤、上移下移、刪除）與欄位綁定用的小工具；各拼塊的參數畫面在 BlockControls.swift
import SwiftUI

struct BlockCard: View {
    let block: Block
    let index: Int
    let model: WorkspaceModel

    func setField<T>(_ keyPath: WritableKeyPath<Block, T>, _ value: T) {
        guard let i = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[i][keyPath: keyPath] = value
    }

    func binding<T>(_ keyPath: WritableKeyPath<Block, T>) -> Binding<T> {
        Binding(
            get: { model.blocks.first(where: { $0.id == block.id })?[keyPath: keyPath] ?? block[keyPath: keyPath] },
            set: { setField(keyPath, $0) }
        )
    }

    func setColumns(_ cols: [ContainerColumn]) {
        guard let i = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[i].columns = cols
    }

    func pathsBinding(_ i: Int) -> Binding<String> {
        Binding(
            get: {
                guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }),
                      i < model.blocks[bi].paths.count else { return block.paths[safe: i] ?? "" }
                return model.blocks[bi].paths[i]
            },
            set: { newValue in
                guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }),
                      i < model.blocks[bi].paths.count else { return }
                model.blocks[bi].paths[i] = newValue
            }
        )
    }

    func removePath(_ i: Int) {
        guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        guard model.blocks[bi].paths.count > 1, i < model.blocks[bi].paths.count else { return }
        model.blocks[bi].paths.remove(at: i)
    }

    func addPath() {
        guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[bi].paths.append("")
    }

    func intFieldBinding(_ keyPath: WritableKeyPath<Block, Int>, range: ClosedRange<Int>) -> Binding<String> {
        Binding(
            get: {
                let current = model.blocks.first(where: { $0.id == block.id })?[keyPath: keyPath] ?? block[keyPath: keyPath]
                return String(current)
            },
            set: { newValue in
                let digits = newValue.filter(\.isNumber)
                guard let n = Int(digits) else { return }
                setField(keyPath, min(max(n, range.lowerBound), range.upperBound))
            }
        )
    }

    @ViewBuilder
    func pathList(_ placeholder: String, addTitle: String = "加入路徑") -> some View {
        ForEach(Array(block.paths.enumerated()), id: \.offset) { i, _ in
            HStack {
                TextField(placeholder, text: pathsBinding(i))
                    .textFieldStyle(.roundedBorder)
                Button {
                    removePath(i)
                } label: {
                    Image(systemName: "minus.circle")
                }
                .disabled(block.paths.count <= 1)
                .help("刪除這一列")
            }
        }
        Button {
            addPath()
        } label: {
            Label(addTitle, systemImage: "plus.circle")
        }
        .buttonStyle(.borderless)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: block.kind.symbol)
                Text(block.kind.title)
                    .font(.headline)
                if block.kind.isWrite {
                    if block.kind == .remove {
                        Text("刪除")
                            .font(.caption2)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(.red.opacity(0.3), in: Capsule())
                    } else {
                        Text("寫入")
                            .font(.caption2)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(.yellow.opacity(0.3), in: Capsule())
                    }
                }
                Spacer()
                if block.kind.category == .filter {
                    Button { model.move(block.id, up: true) } label: {
                        Image(systemName: "chevron.up")
                    }
                    .disabled(index <= 1)
                    .help("上移")
                    Button { model.move(block.id, up: false) } label: {
                        Image(systemName: "chevron.down")
                    }
                    .disabled(index + 1 >= model.blocks.count || model.blocks[index + 1].kind.isSink)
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
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
```

```swift
// File: BlockControls.swift
// File: BlockControls.swift
// 各種拼塊的參數畫面（BlockCard 的一部分）
import SwiftUI

extension BlockCard {
    @ViewBuilder
    var controls: some View {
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
            Picker("讀取方式", selection: binding(\.readMode)) {
                ForEach(ReadMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.menu)
            if block.readMode == .head || block.readMode == .tail {
                Stepper("行數：\(block.count)", value: binding(\.count), in: 1...10000)
            }
            pathList("檔案路徑，例如 /etc/passwd、~/logs/*.log", addTitle: "加入檔案")
            if block.readMode == .follow {
                Text("會一直執行並即時顯示新增的內容，按「停止」結束。要同時執行其他指令，請開新的終端機分頁（⌘T）。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if block.readMode == .pager {
                Text("App 的輸出紀錄本身就能捲動，效果和一次顯示全部相同。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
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
        case .currentDirectory:
            Text("顯示目前所在的完整路徑（pwd）")
                .foregroundStyle(.secondary)
        case .listDirectory:
            pathList("路徑（留空＝目前位置）")
            Toggle("包含隱藏檔（-a）", isOn: binding(\.showAll))
            Toggle("詳細資料（-l）", isOn: binding(\.longFormat))
            Toggle("易讀大小（-h）", isOn: binding(\.humanSizes))
            Picker("排序", selection: binding(\.listSort)) {
                ForEach(ListSort.allCases, id: \.self) { sort in
                    Text(sort.title).tag(sort)
                }
            }
            .pickerStyle(.segmented)
            Toggle("反向排序（-r）", isOn: binding(\.reverse))
        case .changeDirectory:
            Picker("目標", selection: binding(\.target)) {
                ForEach(DirectoryTargetKind.allCases) { t in
                    Text(t.title).tag(t)
                }
            }
            .pickerStyle(.segmented)
            if block.target == .path {
                TextField("路徑，例如 /etc、~/dir1、..", text: binding(\.path))
                    .textFieldStyle(.roundedBorder)
            }
        case .directoryStack:
            Picker("動作", selection: binding(\.stackAction)) {
                ForEach(StackAction.allCases) { a in
                    Text(a.title).tag(a)
                }
            }
            .pickerStyle(.segmented)
            if block.stackAction == .push {
                TextField("路徑", text: binding(\.path))
                    .textFieldStyle(.roundedBorder)
            }
            Text("pushd 會記住目前位置再切換；popd 回到最近記住的位置")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .makeDirectory:
            TextField("目錄路徑，例如 ~/testdir", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
            Toggle("連同上層目錄一起建立（-p）", isOn: binding(\.createParents))
        case .removeDirectory:
            TextField("目錄路徑（必須是空目錄）", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
            Toggle("連同空的上層目錄一起刪除（-p）", isOn: binding(\.createParents))
        case .manual:
            TextField("指令或檔案名稱，例如 bash、passwd", text: binding(\.topic))
                .textFieldStyle(.roundedBorder)
            Picker("模式", selection: binding(\.manualMode)) {
                ForEach(ManualMode.allCases) { m in
                    Text(m.title).tag(m)
                }
            }
            if block.manualMode == .full {
                Picker("章節", selection: binding(\.section)) {
                    Text("不指定").tag(0)
                    ForEach(1...9, id: \.self) { n in
                        Text(String(n)).tag(n)
                    }
                }
            }
        case .text:
            TextEditor(text: binding(\.text))
                .font(.system(.body, design: .monospaced))
                .frame(minHeight: 70, maxHeight: 160)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(.secondary.opacity(0.4)))
            Text("一行會用 echo；多行會整段送給 cat（不需要按 Ctrl-D）。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .saveToFile:
            TextField("檔案路徑，例如 count.txt、~/backup.txt", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
            Picker("寫入方式", selection: binding(\.append)) {
                Text("覆蓋（>）").tag(false)
                Text("附加到最後（>>）").tag(true)
            }
            .pickerStyle(.segmented)
        case .fileType:
            pathList("檔案路徑，例如 /bin/cat", addTitle: "加入檔案")
        case .download:
            TextField("網址，例如 http://…/wolf.jpg", text: binding(\.url))
                .textFieldStyle(.roundedBorder)
            Text("檔案會存到目前位置：\(model.cwdDisplay)")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .touchFile:
            pathList("檔名，例如 today.txt", addTitle: "加入檔案")
            Toggle("指定修改時間（-t）", isOn: binding(\.setTime))
            if block.setTime {
                DatePicker("時間", selection: binding(\.time), displayedComponents: [.date, .hourAndMinute])
            }
        case .copy:
            Text("來源").font(.caption)
            pathList("來源，例如 a.txt、~/dir/*", addTitle: "加入來源")
            TextField("目的地（檔名或目錄）", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
            Toggle("包含目錄與裡面的檔案（-r）", isOn: binding(\.recursive))
        case .move:
            Text("來源").font(.caption)
            pathList("來源，例如 a.txt、~/dir/*", addTitle: "加入來源")
            TextField("目的地：新檔名或目錄", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
        case .remove:
            pathList("要刪除的檔案或目錄", addTitle: "加入")
            Toggle("包含目錄與裡面的所有檔案（-r）", isOn: binding(\.recursive))
            Toggle("不詢問、忽略不存在的檔案（-f）", isOn: binding(\.force))
            Label("刪除後無法復原", systemImage: "exclamationmark.triangle")
                .foregroundStyle(.red)
                .font(.caption)
        case .rename:
            TextField("要找的文字，例如 .conf", text: binding(\.text))
                .textFieldStyle(.roundedBorder)
            TextField("換成，例如 .backup", text: binding(\.replacement))
                .textFieldStyle(.roundedBorder)
            Toggle("只換檔名結尾", isOn: binding(\.onlyAtEnd))
            pathList("要改名的檔案，例如 *.conf", addTitle: "加入")
            Text("需要伺服器有 rename 指令（Debian、Ubuntu 預設有；macOS 沒有）")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .copyBytes:
            TextField("來源，例如 /dev/zero、/dev/random", text: binding(\.source))
                .textFieldStyle(.roundedBorder)
            TextField("目的地檔案，例如 zeroes.txt", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
            HStack(spacing: 8) {
                Stepper("區塊大小：\(block.blockSize) bytes（bs）", value: binding(\.blockSize), in: 1...1_048_576)
                TextField("區塊大小", text: intFieldBinding(\.blockSize, range: 1...1_048_576))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 90)
                    .accessibilityIdentifier("blockSizeField")
            }
            HStack(spacing: 8) {
                Stepper("次數：\(block.count)（count）", value: binding(\.count), in: 1...1000)
                TextField("次數", text: intFieldBinding(\.count, range: 1...1000))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 90)
                    .accessibilityIdentifier("countField")
            }
            Text("共複製 \(block.blockSize * block.count) bytes。目的地檔案會被覆蓋；不能寫入 /dev/ 底下的裝置。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .byteDump:
            Picker("顯示方式", selection: binding(\.byteFormat)) {
                ForEach(ByteFormat.allCases, id: \.self) { format in
                    Text(format.title).tag(format)
                }
            }
            .pickerStyle(.segmented)
            pathList("檔案路徑，例如 zeroes.txt", addTitle: "加入檔案")
            Text("每行開頭是位置（八進位）；* 表示和上一行相同、省略不顯示。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .terminalDevice:
            Toggle("保持開啟，接收其他分頁送來的文字", isOn: binding(\.keepOpen))
            Text("會顯示這個分頁的終端機裝置（例如 /dev/pts/0）。在另一個分頁用「輸入文字」＋「存到檔案」，把檔案路徑填成這個裝置，文字就會出現在這裡。按「停止」結束。")
                .font(.caption)
                .foregroundStyle(.secondary)
        // 【Claude 暫時】07a 新增拼塊後先讓專案能編譯，之後的步驟拿掉
        default:
            EmptyView()
        }
    }
}
```

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。