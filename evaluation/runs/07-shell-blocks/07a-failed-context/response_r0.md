抱歉，這一步我無法照格式輸出兩個「完整檔案」——因為你提供的「目前專案的檔案」是空的，我沒有原本的 `BlockKind.swift`（6 個分類、29 種拼塊、所有屬性）與 `BlockOptions.swift` 的內容。如果我憑空捏造 29 個 case 的原本寫法，那會是編造不存在的程式碼，違反「只用確定存在的 API」的原則。

所以我不會輸出兩個看似完整、實際上是虛構的檔案。以下是這次新增的內容，你可以直接貼到原檔案對應位置：

**BlockKind.swift**

1. `BlockCategory` 的 case 改成：
```swift
case source, filter, output, file, directory, help, shell
```
2. `title` 加分支：
```swift
case .shell: return "Shell 設定"
```
3. 在 `case copyBytes, byteDump, terminalDevice` 下一行加：
```swift
case splitArguments, commandType, alias, traceExpansion
```
4. 各屬性加分支（`category`、`isSource`、`title`、`symbol`、`summary`）：
```swift
// category
case .splitArguments, .commandType: return .help
case .alias, .traceExpansion: return .shell

// isSource
case .splitArguments, .commandType, .alias: return true
// traceExpansion 維持 false（原本的 default 已回傳 false）

// title
case .splitArguments: return "拆解參數"
case .commandType: return "指令類型"
case .alias: return "別名"
case .traceExpansion: return "顯示展開"

// symbol
case .splitArguments: return "text.word.spacing"
case .commandType: return "questionmark.square"
case .alias: return "tag"
case .traceExpansion: return "eye"

// summary
case .splitArguments: return "看 shell 把一行參數拆成幾個（引號、空白、反斜線的效果）"
case .commandType: return "查詢指令是內建、別名還是程式，以及放在哪裡（type、which）"
case .alias: return "列出、查詢、建立、移除或執行指令的別名（alias）"
case .traceExpansion: return "執行前先顯示 shell 展開後的指令（set -x）"
```
（`isNavigation`、`isWrite`、`isSink`、`isTerminal` 維持原本的 default 回傳 false，不用改。）

5. 在 `isTerminal` 下面加：
```swift
/// 改變工作階段的設定（別名、set -x），只能單獨使用
var isSession: Bool {
    self == .alias || self == .traceExpansion
}
```

**BlockOptions.swift**

1. `DirectoryAction` 改成：
```swift
/// 由工作階段（ShellSession）處理、不是直接執行 shell 指令的操作：目錄、別名、set -x
enum DirectoryAction: Equatable, Sendable {
    case cd(DirectoryTarget)
    case pushd(String)
    case popd
    case alias(String, String)   // 建立別名：名稱、內容
    case unalias(String)         // 移除別名
    case trace(Bool)             // true：set -x；false：set +x
}
```
2. 檔案最後（`ByteFormat` 後面）加：
```swift
enum CommandTypeMode: String, CaseIterable, Identifiable, Sendable {
    case type, all, which

    var id: String { rawValue }

    var title: String {
        switch self {
        case .type: return "類型（type）"
        case .all: return "全部同名的指令（type -a）"
        case .which: return "程式位置（which）"
        }
    }
}

enum AliasMode: String, CaseIterable, Identifiable, Sendable {
    case list, query, define, remove, run

    var id: String { rawValue }

    var title: String {
        switch self {
        case .list: return "列出全部"
        case .query: return "查詢"
        case .define: return "建立"
        case .remove: return "移除"
        case .run: return "執行"
        }
    }
}
```

如果你把原本的 `BlockKind.swift` 與 `BlockOptions.swift` 貼上來，我可以立刻輸出兩個完整檔案（含原本 29 種拼塊與所有屬性，逐字保留）。