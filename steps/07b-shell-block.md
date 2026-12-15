上一步新增了 4 種拼塊（`splitArguments`、`commandType`、`alias`、`traceExpansion`）、`isSession`、`CommandTypeMode`、`AliasMode`，以及 `DirectoryAction` 的 3 個新 case。這一步加上**欄位、工作階段操作與管線規則**。**只修改這 2 個檔案**：`Block.swift`、`Pipeline.swift`。其他檔案都不要動，也不要輸出。

原本的欄位、函式與規則一律**保持原樣**，只加新的東西或照下面改。

## 可以使用的 API（已完成，不要修改）
```swift
// VisualTerminalCore
ShellSession.isValidAliasName(_ name: String) -> Bool   // 英文字母、數字、_ . + -，不以 - 開頭
struct ShellAlias { init(name: String, value: String); var definition: String }   // definition 是 "alias city='echo Antwerp'"
// BlockKind.swift
kind.isSession: Bool    // alias、traceExpansion
```

## 一、Block.swift

### 1. 新增 9 個欄位（加在 `var keepOpen = true` 那一行的下一行，依這個順序）
```swift
var noNewline = false              // 輸入文字：不換行（echo -n）
var interpretEscapes = false       // 輸入文字：解讀 \t \n（echo -e）
var useBinEcho = false             // 輸入文字：用 /bin/echo 程式，不用 shell 內建的 echo
var interactive = false            // 刪除：逐一詢問（rm -i）
var commandTypeMode: CommandTypeMode = .type   // 指令類型；指令名稱用原本的 paths
var aliasMode: AliasMode = .list
var aliasName = ""
var aliasValue = ""
var traceOn = true                 // 顯示展開：true 是 set -x、false 是 set +x
```
（「拆解參數」用原本的 `text` 欄位，不用新增。）`init(kind:)` 不用改。

### 2. `directoryAction`：在 `default: return nil` 的前面加 2 個分支
```swift
case .alias:
    let name = aliasName.trimmingCharacters(in: .whitespaces)
    switch aliasMode {
    case .define:
        guard ShellSession.isValidAliasName(name),
              !aliasValue.trimmingCharacters(in: .whitespaces).isEmpty,
              !aliasValue.contains("\n") else { return nil }
        return .alias(name, aliasValue)
    case .remove:
        guard ShellSession.isValidAliasName(name) else { return nil }
        return .unalias(name)
    case .list, .query, .run:
        return nil
    }
case .traceExpansion:
    return .trace(traceOn)
```
注意：`aliasValue` 不要去掉前後空白（照使用者輸入的內容）。

### 3. `displayCommand`：在 `default: return command` 的前面加 2 個分支
```swift
case .alias:
    switch directoryAction {
    case .alias(let name, let value): return ShellAlias(name: name, value: value).definition
    case .unalias(let name): return "unalias " + name
    default: return command
    }
case .traceExpansion:
    return traceOn ? "set -x" : "set +x"
```

## 二、Pipeline.swift

### 1. `pipelineCommand`：工作階段拼塊只能單獨使用
在第二行 `if blocks.contains(where: { $0.kind.isTerminal }) && blocks.count != 1 { return nil }` 的下一行加：
```swift
if blocks.contains(where: { $0.kind.isSession }) && blocks.count != 1 { return nil }
```

### 2. `pipelineAction` 改成
```swift
func pipelineAction(_ blocks: [Block]) -> DirectoryAction? {
    guard blocks.count == 1 else { return nil }
    return blocks[0].directoryAction
}
```
（只有目錄、別名的建立與移除、顯示展開會有 `directoryAction`，其他拼塊是 nil，所以結果和原本一樣，只是多了新的操作。）

### 3. 新增函式（放在 `pipelineIsTerminal` 的下面）
```swift
/// 執行時保持鍵盤輸入開啟，讓使用者回答詢問：
/// 刪除（rm -i，或 rm 的別名是 rm -i）、執行別名（別名的內容可能會詢問）
func pipelineAcceptsInput(_ blocks: [Block]) -> Bool {
    blocks.contains { $0.kind == .remove || ($0.kind == .alias && $0.aliasMode == .run) }
}
```

`pipelineIsWrite`、`pipelineIsTerminal`、`pipelineDisplay`、`escapeFind`、`escapeReplacement` 都不要改。

請輸出 2 個完整檔案，每個檔案前一行寫 `// File: 檔名.swift`。
