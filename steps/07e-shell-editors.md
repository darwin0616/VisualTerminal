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
