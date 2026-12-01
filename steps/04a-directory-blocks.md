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
