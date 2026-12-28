請替 VisualTerminal 第 27 章的拼塊加上設定畫面。前兩步已經做好宣告與欄位：`userIdentity`（我的帳號，欄位 `identityTool: IdentityTool`、`userName`）、`addUser`（新增帳號，欄位 `userName`），原本的 `onlineUsers`（登入的使用者）多了 `usersTool: UsersTool`（`who`、`w`）。三個 enum 都有 `title`。**只修改 `BlockControls.swift` 這 1 個檔案**，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解）一律保持原樣。

1. 原本的 `case .onlineUsers:` 整段換成（說明文字保留，前面加上選擇器）：
```swift
        case .onlineUsers:
            Picker("指令", selection: binding(\.usersTool)) {
                ForEach(UsersTool.allCases, id: \.self) { tool in
                    Text(tool.title).tag(tool)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("usersToolPicker")
            Text("只有用終端機登入的才會列出；這個 App 的一般指令不算登入，「終端機裝置」拼塊才算。")
                .font(.caption)
                .foregroundStyle(.secondary)
```
2. 檔案裡有一段暫時的寫法（`// 【Claude 暫時】第 27 章的新拼塊還沒有畫面…` 加上 `default: EmptyView()`），把這 3 行**整段刪掉**，換成下面 2 個 case：
```swift
        case .userIdentity:
            Picker("顯示", selection: binding(\.identityTool)) {
                ForEach(IdentityTool.allCases, id: \.self) { tool in
                    Text(tool.title).tag(tool)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("identityToolPicker")
            if block.identityTool == .id {
                TextField("帳號名稱（空白是自己），例如 valentina", text: binding(\.userName))
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("userNameField")
                Text("uid 是帳號的編號，gid 是主要群組，groups 是所有所屬的群組。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .addUser:
            TextField("帳號名稱，例如 valentina", text: binding(\.userName))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("userNameField")
            Text("只能用小寫英文字母、數字、_ 與 -。新增帳號需要 root 權限，一般帳號執行會失敗（Permission denied）。")
                .font(.caption)
                .foregroundStyle(.secondary)
```

請輸出完整的 1 個檔案，前一行寫 `// File: BlockControls.swift`（檔案內容裡不要再重複這一行）。

【目前專案的檔案】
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
            if block.readMode == .redirect {
                Text("由 shell 打開檔案，再當成 cat 的輸入。只能選一個檔案，不能用萬用字元。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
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
            Toggle("整個單字（-w）", isOn: binding(\.wholeWord))
            Toggle("使用正規表示式", isOn: binding(\.useRegex))
            if block.useRegex {
                Picker("種類", selection: binding(\.regexSyntax)) {
                    ForEach(RegexSyntax.allCases, id: \.self) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }
            Picker("顯示範圍", selection: binding(\.contextMode)) {
                ForEach(ContextMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.menu)
            if block.contextMode != .none {
                Stepper("前後行數：\(block.contextLines)", value: binding(\.contextLines), in: 1...100)
            }
        case .replace:
            sedControls
        case .head, .tail:
            Stepper("行數：\(block.count)", value: binding(\.count), in: 1...10000)
        case .sort:
            Toggle("由大到小", isOn: binding(\.reverse))
            Toggle("依數字大小", isOn: binding(\.numeric))
            Stepper(block.sortColumn == 0 ? "比較：整行" : "比較：從第 \(block.sortColumn) 欄開始（-k\(block.sortColumn)）", value: binding(\.sortColumn), in: 0...50)
        case .countLines:
            Picker("計算", selection: binding(\.countMode)) {
                ForEach(CountMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
        case .unique:
            Picker("方式", selection: binding(\.uniqueMode)) {
                ForEach(UniqueMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.menu)
            if block.uniqueMode != .sorted {
                Text("uniq 只比較相鄰的行，通常前面要先接「排序」。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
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
            Toggle("代入變數（$USER 換成它的值）", isOn: Binding(
                get: { block.expandVariables },
                set: { on in
                    setField(\.expandVariables, on)
                    if on { setField(\.expandFiles, false) }
                }
            ))
            Toggle("展開檔名（* 換成目前位置的檔名）", isOn: Binding(
                get: { block.expandFiles },
                set: { on in
                    setField(\.expandFiles, on)
                    if on { setField(\.expandVariables, false) }
                }
            ))
            let multiLine = !block.expandVariables && !block.expandFiles && block.text.trimmingCharacters(in: .newlines).contains("\n")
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
            if !block.append {
                Toggle("強制覆蓋（>|），不管「保護檔案」", isOn: binding(\.forceOverwrite))
            }
            Toggle("最後一個指令的錯誤訊息也存進去（2>&1）", isOn: binding(\.includeErrors))
            if model.noclobber && !block.append && !block.forceOverwrite {
                Text("保護檔案已開啟：檔案已經存在時會顯示錯誤，不會覆蓋。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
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
            Toggle("使用正規表示式（Perl）", isOn: binding(\.replaceRegex))
            if !block.replaceRegex {
                Toggle("只換檔名結尾", isOn: binding(\.onlyAtEnd))
            }
            Toggle("每一個都換（g）", isOn: binding(\.renameAll))
            Toggle("不分大小寫（i）", isOn: binding(\.replaceIgnoreCase))
            Toggle("只預覽，不改名（-n）", isOn: binding(\.renamePreview))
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
            Toggle("取代文字（:s/舊/新）", isOn: binding(\.substituteOn))
            if block.substituteOn {
                HStack {
                    TextField("舊", text: binding(\.substituteOld))
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("substituteOldField")
                    Text("→")
                    TextField("新", text: binding(\.substituteNew))
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("substituteNewField")
                }
            }
            if case .again(let event)? = block.directoryAction {
                if let found = model.history.find(event) {
                    Text(event.applying(to: found.command).map { "會執行：" + $0 } ?? "「\(found.command)」裡沒有要取代的文字")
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
        case .errorOutput:
            Picker("錯誤訊息", selection: binding(\.errorMode)) {
                ForEach(ErrorMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            switch block.errorMode {
            case .discard:
                Text("不顯示前一個指令的錯誤訊息。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .file:
                TextField("錯誤訊息的檔案，例如 errors.txt", text: binding(\.path))
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("errorFileField")
                Picker("寫入方式", selection: binding(\.append)) {
                    Text("覆蓋（2>）").tag(false)
                    Text("附加到最後（2>>）").tag(true)
                }
                .pickerStyle(.segmented)
            case .merge:
                Text("錯誤訊息和輸出合在一起，後面的過濾才看得到。要一起存到檔案，請用「存到檔案」的選項。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text("只作用在前一個指令。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .overwriteGuard:
            Picker("設定", selection: binding(\.noclobberOn)) {
                Text("開啟（set -o noclobber）").tag(true)
                Text("關閉（set +o noclobber）").tag(false)
            }
            .pickerStyle(.segmented)
            Text("目前：\(model.noclobber ? "開啟" : "關閉")。開啟後，「存到檔案」不會覆蓋已經存在的檔案；附加（>>）和強制覆蓋（>|）不受影響。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .cutColumns:
            Picker("依據", selection: binding(\.cutByCharacter)) {
                Text("分隔字元").tag(false)
                Text("字元位置（-c）").tag(true)
            }
            .pickerStyle(.segmented)
            HStack {
                if !block.cutByCharacter {
                    Text("分隔字元")
                    TextField("Tab", text: binding(\.delimiter))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 60)
                        .accessibilityIdentifier("delimiterField")
                }
                Text(block.cutByCharacter ? "第幾個字元" : "第幾欄")
                TextField("例如 1,3 或 2-7", text: binding(\.columnList))
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("columnListField")
            }
            if !block.cutByCharacter {
                Text("分隔字元只能是一個字元，例如 : 或空白；留空是 Tab。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .translate:
            Picker("動作", selection: binding(\.translateMode)) {
                ForEach(TranslateMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            TextField("字元，例如 a-z", text: binding(\.text))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("translateFromField")
            if block.translateMode == .replace {
                TextField("換成，例如 A-Z", text: binding(\.replacement))
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("translateToField")
            }
            Text("逐字元處理，不是整個單字。a-z 是範圍，\\n 是換行，\\t 是 tab；空白也算一個字元。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .compareLines:
            TextField("要比較的檔案，例如 DICT", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("compareFileField")
            Picker("顯示", selection: binding(\.compareMode)) {
                ForEach(CompareMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.menu)
            Text("前面的結果和檔案都要先排序，結果才正確。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .tee:
            TextField("檔案路徑，例如 temp.txt", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("teeFileField")
            Picker("寫入方式", selection: binding(\.append)) {
                Text("覆蓋").tag(false)
                Text("附加到最後（-a）").tag(true)
            }
            .pickerStyle(.segmented)
            if model.noclobber && !block.append {
                Text("「保護檔案」對 tee 沒有作用：檔案已經存在時仍然會覆蓋。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .onlineUsers:
            Text("只有用終端機登入的才會列出；這個 App 的一般指令不算登入，「終端機裝置」拼塊才算。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .networkInfo:
            Picker("指令", selection: binding(\.networkTool)) {
                ForEach(NetworkTool.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            Text("較新的 Linux 可能只有 ip；macOS 只有 ifconfig。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .findFiles:
            findControls
        case .locateFiles:
            TextField("檔名或路徑的一部分，例如 hosts", text: binding(\.text))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("locateField")
            Toggle("不分大小寫（-i）", isOn: binding(\.ignoreCase))
            TextField("索引檔（留空是系統索引）", text: binding(\.indexFile))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("indexFileField")
            Text("locate 查的是索引，不是磁碟，所以找不到剛建立的檔案，要先「建立索引」。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .updateIndex:
            TextField("索引檔，例如 ~/my.db（留空是系統索引，需要 root）", text: binding(\.indexFile))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("indexFileField")
            if !block.indexFile.trimmingCharacters(in: .whitespaces).isEmpty {
                TextField("要收錄的目錄（留空是家目錄）", text: binding(\.source))
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("indexRootField")
                Text("索引檔如果已經存在會被覆蓋。「快速尋找」要填同一個索引檔。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .compress, .decompress:
            Picker("格式", selection: binding(\.compressTool)) {
                ForEach(CompressTool.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            pathList(block.kind == .compress ? "要壓縮的檔案，例如 text.txt" : "壓縮檔，例如 text.txt.gz", addTitle: "加入檔案")
            Toggle("保留原本的檔案（-k）", isOn: binding(\.keepOriginal))
            if !block.keepOriginal {
                Text(block.kind == .compress ? "壓縮後，原本的檔案會換成 .gz 或 .bz2。" : "解壓縮後，壓縮檔會換成原本的檔案。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .showDate:
            Picker("顯示", selection: binding(\.dateMode)) {
                ForEach(DateMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.menu)
            if block.dateMode == .custom {
                TextField("格式，例如 %A %d-%m-%Y", text: binding(\.text))
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("dateFormatField")
                Text("%Y 年、%m 月、%d 日、%H 時、%M 分、%S 秒、%A 星期")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if block.dateMode == .convert {
                TextField("從 1970 年開始的秒數", text: binding(\.unixSeconds))
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("unixSecondsField")
                Text("macOS 的 date 沒有 -d 選項。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text("這是伺服器的時間，時區可能和這台 Mac 不同。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .calendar:
            Picker("範圍", selection: binding(\.calendarMode)) {
                ForEach(CalendarMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            if block.calendarMode == .month {
                Stepper("月：\(block.calendarMonth)", value: binding(\.calendarMonth), in: 1...12)
            }
            if block.calendarMode != .current {
                HStack {
                    Text("年")
                    TextField("年", value: binding(\.calendarYear), format: .number.grouping(.never))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)
                        .accessibilityIdentifier("calendarYearField")
                }
            }
        case .editFile:
            pathList("要修改的檔案，例如 today、*.conf", addTitle: "加入檔案")
            sedControls
            Text("會直接改掉檔案的內容，不會留下備份。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .changeMode:
            pathList("檔名，例如 first.bash、*.sh", addTitle: "加入檔案")
            Picker("誰", selection: binding(\.modeWho)) {
                ForEach(ModeWho.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            Picker("動作", selection: binding(\.modeOperation)) {
                ForEach(ModeOperation.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            Toggle("讀取（r）", isOn: binding(\.modeRead))
            Toggle("寫入（w）", isOn: binding(\.modeWrite))
            Toggle("執行（x）", isOn: binding(\.modeExecute))
            Text("script 要先加上執行權限（+x），才能用 ./檔名 執行。")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .runScript:
            TextField("script 的檔名，例如 first.bash", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("scriptPathField")
            Picker("執行方式", selection: binding(\.scriptMode)) {
                ForEach(ScriptMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .accessibilityIdentifier("scriptModePicker")
            pathList("參數，例如 one、*.txt", addTitle: "加入參數")
            Text("參數依序是 $1、$2…；script 用 read 詢問時，可以在輸出紀錄下方輸入回答。")
                .font(.caption)
                .foregroundStyle(.secondary)
            switch block.scriptMode {
            case .direct:
                Text("要先用「變更權限」加上執行（+x）；第一行的 #! 決定用哪個 shell 執行。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .bash:
                Text("不需要執行權限，也不看第一行的 #!。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .trace:
                Text("不需要執行權限；每一行執行前，先顯示展開後的指令（+ 開頭，註解不會顯示）。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .source, .dot:
                Text("在目前的 shell 執行：script 設定的變數、cd 到的位置都會留下來。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        // 【Claude 暫時】第 27 章的新拼塊還沒有畫面（之後的步驟會換掉）
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var sedControls: some View {
        TextField("找", text: binding(\.text))
            .textFieldStyle(.roundedBorder)
            .accessibilityIdentifier("sedFindField")
        TextField("取代成", text: binding(\.replacement))
            .textFieldStyle(.roundedBorder)
            .accessibilityIdentifier("sedReplaceField")
        Toggle("每一行的每一個都換（g）", isOn: binding(\.replaceAll))
        Toggle("不分大小寫（I）", isOn: binding(\.replaceIgnoreCase))
        Toggle("使用正規表示式", isOn: binding(\.replaceRegex))
        if block.replaceRegex {
            Picker("種類", selection: binding(\.regexSyntax)) {
                ForEach(RegexSyntax.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            if block.regexSyntax == .perl {
                Text("sed 不支援 Perl，請選基本或延伸。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                // 【Claude 修正】畫面上要一個反斜線，Swift 字串裡寫兩個（原本寫了四個）
                Text(". 任何字元、^ 行首、$ 行尾；換成裡的 & 是找到的文字。基本：\\(…\\) 分組、\\{2,3\\} 次數；延伸：(…)、{2,3}。分組用 \\1、\\2 引用。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var findControls: some View {
        pathList("從哪裡開始找，例如 ~、/etc（留空是目前位置）", addTitle: "加入位置")
        TextField("名稱，例如 *.conf（留空是全部）", text: binding(\.text))
            .textFieldStyle(.roundedBorder)
            .accessibilityIdentifier("findNameField")
        Toggle("不分大小寫（-iname）", isOn: binding(\.ignoreCase))
        Toggle("名稱不加引號，讓 shell 先展開", isOn: binding(\.expandPattern))
        if block.expandPattern {
            Text("目前位置有符合的檔案時，shell 會先換成那些檔名，結果會不同，甚至語法錯誤。一般不要打開。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        Picker("類型", selection: binding(\.findType)) {
            ForEach(FindType.allCases, id: \.self) { mode in
                Text(mode.title).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        Picker("修改時間", selection: binding(\.findTimeMode)) {
            ForEach(FindTimeMode.allCases, id: \.self) { mode in
                Text(mode.title).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        if block.findTimeMode == .dates {
            Toggle("晚於", isOn: binding(\.useStart))
            if block.useStart {
                DatePicker("晚於", selection: binding(\.startTime), displayedComponents: [.date, .hourAndMinute])
            }
            Toggle("不晚於", isOn: binding(\.useEnd))
            if block.useEnd {
                DatePicker("不晚於", selection: binding(\.endTime), displayedComponents: [.date, .hourAndMinute])
            }
        }
        if block.findTimeMode == .files {
            TextField("比這個檔案新（-newer）", text: binding(\.newerFile))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("newerFileField")
            TextField("不比這個檔案新（! -newer）", text: binding(\.olderFile))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("olderFileField")
        }
        Picker("對每個檔案", selection: binding(\.findAction)) {
            ForEach(FindAction.allCases, id: \.self) { mode in
                Text(mode.title).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        if block.findAction == .copy || block.findAction == .move {
            TextField(block.findAction == .copy ? "複製到哪個目錄，例如 ~/backup" : "移到哪個目錄，或新檔名，例如 {}l", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("findTargetField")
            Text("{} 代表找到的檔案（包含路徑），例如 {}l 會把 one.htm 改名成 one.html。沒有 {} 時當成目錄，目錄要先存在。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        if block.findAction != .list {
            Toggle("逐一詢問（-ok）：執行時在輸出紀錄下方回答 y 或 n", isOn: binding(\.askEach))
            Text("執行前會先列出找到的檔案。目錄要用「類型」排除，cp 與 rm 不能處理目錄。")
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