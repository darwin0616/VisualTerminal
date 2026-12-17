請替 VisualTerminal 加上「展開萬用字元」「展開檔名」的開關（第 17 章用）。**只修改這 2 個檔案**：`BlockCard.swift`、`BlockControls.swift`，其他檔案都不要動，也不要輸出。沒有提到的畫面一律保持原樣。

`Block` 已經有：`expandWildcards: Bool`、`hasWildcardPath: Bool`、`expandFiles: Bool`。

## 一、BlockCard.swift
`pathList` 的最後（「加入」按鈕的 `.buttonStyle(.borderless)` 之後，仍在 `pathList` 裡）新增：
```swift
if block.hasWildcardPath {
    Toggle("展開萬用字元（* 任意文字、? 一個字元、[0-9] 其中一個字元）", isOn: binding(\.expandWildcards))
    if !block.expandWildcards {
        Text("不展開：* ? [ ] 當成檔名裡的一般字元。")
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}
```

## 二、BlockControls.swift（只改 `case .text:`）
1. `Toggle("代入變數（$USER 換成它的值）", isOn: binding(\.expandVariables))` 換成下面兩個開關，兩個不能同時開啟（寫法和 `case .remove` 裡的「逐一詢問」「不詢問」相同）：
   - 「代入變數（$USER 換成它的值）」：對應 `expandVariables`；開啟時把 `expandFiles` 設成 false。
   - 「展開檔名（* 換成目前位置的檔名）」：對應 `expandFiles`；開啟時把 `expandVariables` 設成 false。
2. `let multiLine = !block.expandVariables && …` 改成 `let multiLine = !block.expandVariables && !block.expandFiles && …`（後面不變）。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。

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
                    .disabled(!model.canMove(block.id, up: true))
                    .help("上移")
                    Button { model.move(block.id, up: false) } label: {
                        Image(systemName: "chevron.down")
                    }
                    .disabled(!model.canMove(block.id, up: false))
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
        .background(
            block.kind.isConnector || block.kind == .background
                ? Color.accentColor.opacity(0.15)
                : Color(nsColor: .textBackgroundColor)
        )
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
            Toggle("代入變數（$USER 換成它的值）", isOn: binding(\.expandVariables))
            let multiLine = !block.expandVariables && block.text.trimmingCharacters(in: .newlines).contains("\n")
            Toggle("不換行（-n）", isOn: binding(\.noNewline))
                .disabled(multiLine)
            Toggle("解讀 \\t（tab）與 \\n（換行）（-e）", isOn: binding(\.interpretEscapes))
                .disabled(multiLine)
            Toggle("使用 /bin/echo 程式（不是 shell 內建的 echo）", isOn: binding(\.useBinEcho))
                .disabled(multiLine)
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
            Toggle("逐一詢問（-i）：執行時在輸出紀錄下方回答 y 或 n", isOn: Binding(
                get: { block.interactive },
                set: { on in
                    setField(\.interactive, on)
                    if on { setField(\.force, false) }
                }
            ))
            Toggle("不詢問、忽略不存在的檔案（-f）", isOn: Binding(
                get: { block.force },
                set: { on in
                    setField(\.force, on)
                    if on { setField(\.interactive, false) }
                }
            ))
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
        case .splitArguments:
            TextField("參數，例如 'file 42.txt' \"file 33.txt\" a\\ b", text: binding(\.text))
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
                .accessibilityIdentifier("argumentsField")
            Text("照你在指令後面打的樣子填寫，引號、反斜線都照原樣。每個參數會顯示成一行 [ ]，行數就是參數的個數。不能包含 ; | & < > ` $(（不會執行其他指令）。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .commandType:
            Picker("查詢", selection: binding(\.commandTypeMode)) {
                ForEach(CommandTypeMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            pathList("指令名稱，例如 tac、echo、passwd", addTitle: "加入指令")
            Text("type 顯示是內建指令、別名還是程式；type -a 列出所有同名的指令（排在前面的會被執行）；which 只找程式的位置。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .alias:
            Picker("操作", selection: binding(\.aliasMode)) {
                ForEach(AliasMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            switch block.aliasMode {
            case .list:
                Text("列出目前所有的別名（alias）。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .query:
                TextField("別名名稱，例如 rm", text: binding(\.aliasName))
                    .textFieldStyle(.roundedBorder)
            case .define:
                TextField("名稱，例如 city", text: binding(\.aliasName))
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("aliasNameField")
                TextField("內容，例如 echo Antwerp", text: binding(\.aliasValue))
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("aliasValueField")
                Text("建立後，這個分頁之後執行的指令都會使用這個別名（中斷連線後消失）。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .remove, .run:
                if model.aliases.isEmpty {
                    Text("目前沒有別名，請先建立。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Picker("別名", selection: binding(\.aliasName)) {
                        Text("請選擇").tag("")
                        ForEach(model.aliases, id: \.name) { alias in
                            Text(alias.name).tag(alias.name)
                        }
                    }
                }
            }
            if !model.aliases.isEmpty {
                Text("目前的別名")
                    .font(.caption)
                ForEach(model.aliases, id: \.name) { alias in
                    Text(alias.definition)
                        .font(.system(.caption, design: .monospaced))
                }
            }
        case .traceExpansion:
            Picker("設定", selection: binding(\.traceOn)) {
                Text("開啟（set -x）").tag(true)
                Text("關閉（set +x）").tag(false)
            }
            .pickerStyle(.segmented)
            Text("目前：\(model.trace ? "開啟" : "關閉")。開啟後，每個指令執行前會先顯示 shell 展開後真正執行的指令（+ 開頭的行），例如別名會換成它的內容。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .wait:
            HStack {
                Text("秒數")
                TextField("秒數", text: intFieldBinding(\.seconds, range: 1...86400))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 90)
                    .accessibilityIdentifier("secondsField")
                Stepper("", value: binding(\.seconds), in: 1...86400).labelsHidden()
            }
            Text("暫停指定的秒數，沒有輸出。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .thenAlways:
            Text("前一段結束後，不管成功或失敗，都執行下一段。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .thenSuccess:
            Text("前一段成功（結束碼 0）才執行下一段。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .thenFailure:
            Text("前一段失敗（結束碼不是 0）才執行下一段。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .background:
            Text("不等這一行結束，可以馬上執行別的指令。輸出會留在紀錄裡，按那一筆的「停止」可以結束它。不能和「然後（;）」一起用。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .variable:
            Picker("操作", selection: binding(\.variableMode)) {
                ForEach(VariableMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            TextField("名稱，例如 answer", text: binding(\.variableName))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("variableNameField")
            if block.variableMode == .set {
                TextField("值，例如 42", text: binding(\.variableValue))
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("variableValueField")
                Toggle("代入變數（$LANG 換成它的值）", isOn: binding(\.expandVariables))
                Toggle("同時匯出（export）：子 shell 與程式也看得到", isOn: binding(\.exportVariable))
            }
            switch block.variableMode {
            case .set:
                Text("設定後，這個分頁之後執行的指令都看得到（中斷連線後消失）。設定 PS1 會改變輸出紀錄的提示字元，例如 \\t \\u@\\h \\W$ 。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .export:
                Text("讓已經設定的變數，在子 shell 與執行的程式裡也看得到。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .unset:
                Text("移除之後，代入這個變數會得到空白。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !model.variables.isEmpty {
                Text("目前的變數")
                    .font(.caption)
                ForEach(model.variables, id: \.name) { variable in
                    Text(variable.definition)
                        .font(.system(.caption, design: .monospaced))
                }
            }
        case .listVariables:
            Picker("範圍", selection: binding(\.variableScope)) {
                ForEach(VariableScope.allCases, id: \.self) { scope in
                    Text(scope.title).tag(scope)
                }
            }
            .pickerStyle(.segmented)
            Text("set 列出全部的變數；env 只列出已匯出的，也就是子 shell 與程式看得到的。後面可以接「搜尋」。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .childShell:
            Text("執行後，在輸出紀錄下方的輸入欄打指令，例如 echo $var2，按 Return 送出；「結束輸入（Ctrl-D）」離開。沒有匯出的變數在子 shell 裡看不到。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .embed:
            Text("左邊整段先在子 shell 執行，輸出當成右邊指令的參數，例如 ls -l $(which passwd)。右邊可以接「輸入文字」「列出目錄」「讀取檔案」「檔案類型」。子 shell 裡的切換目錄與變數不會影響外面。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .unboundCheck:
            Picker("設定", selection: binding(\.nounsetOn)) {
                Text("開啟（set -u）").tag(true)
                Text("關閉（set +u）").tag(false)
            }
            .pickerStyle(.segmented)
            Text("目前：\(model.nounset ? "開啟" : "關閉")。開啟後，使用不存在的變數時會顯示 unbound variable 並停止，不會代入空白。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .historyList:
            Toggle("只列出最近的指令", isOn: binding(\.historyLimited))
            if block.historyLimited {
                Stepper("數量：\(block.count)", value: binding(\.count), in: 1...10000)
            }
            Text("列出這個分頁執行過的指令與編號。紀錄只放在 App 裡，中斷連線後消失，不會寫入伺服器的歷史檔。數量上限依 HISTSIZE 變數，沒有設定時是 1000。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .historyRepeat:
            Picker("要重複的指令", selection: binding(\.repeatMode)) {
                ForEach(RepeatMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            switch block.repeatMode {
            case .last:
                EmptyView()
            case .number:
                HStack {
                    Text("編號")
                    TextField("編號", text: intFieldBinding(\.repeatNumber, range: 1...1_000_000))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 90)
                        .accessibilityIdentifier("repeatNumberField")
                }
            case .prefix, .containing:
                TextField(block.repeatMode == .prefix ? "指令的開頭，例如 echo" : "指令裡包含的文字", text: binding(\.repeatText))
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("repeatTextField")
            }
            if case .again(let event)? = block.directoryAction {
                if let found = model.history.find(event) {
                    Text("會執行：" + found.command)
                        .font(.system(.caption, design: .monospaced))
                        .lineLimit(2)
                } else {
                    Text("找不到符合的指令")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Text("執行後，拼塊區會換成當時的拼塊；寫入或刪除的指令一樣會先確認。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
```

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。