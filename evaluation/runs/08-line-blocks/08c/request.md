請替 VisualTerminal 加上「一行多個指令」的組裝規則（第 13 章：`;`、`&&`、`||`、`&`）。**只修改 `Pipeline.swift`**，其他檔案都不要動，也不要輸出。

## 背景
拼塊清單 `[Block]` 現在可以包含連接拼塊（`kind.isConnector`：然後 `;`、成功才 `&&`、失敗才 `||`）與最後的「背景執行」（`.background`）。連接拼塊把清單分成好幾**段**，每一段就是原本的一條管線。例如：

`[切換目錄 /etc] [成功才] [列出目錄]` → `cd /etc && ls`

## 一、保持原樣
`escapeFind`、`escapeReplacement`、`pipelineIsTerminal`、`pipelineAction`、`pipelineDisplay` 完全不要改。

## 二、把原本的 `pipelineCommand` 改名成 `segmentParts`
原本的 `func pipelineCommand(_ blocks: [Block]) -> String?` 改成：
```swift
/// 一段（原本的一條管線）的指令；head 是指令，trailer 是接在整行後面的多行文字（heredoc），沒有時是空字串
private func segmentParts(_ blocks: [Block]) -> (head: String, trailer: String)?
```
檢查規則與組裝方式**全部照原本的**，只有結尾不同：原本是 `result += trailer`，現在改成分開回傳 `(result, body.first?.heredocTrailer ?? "")`。

## 三、新增
```swift
/// 一段指令，以及它前面的連接拼塊（第一段是 nil）
struct PipelineSegment {
    var connector: BlockKind?
    var blocks: [Block]
}

/// 依連接拼塊分段（最後的「背景執行」不算在任何一段裡）。空清單回傳一個空的段。
func pipelineSegments(_ blocks: [Block]) -> [PipelineSegment]

/// 最後一塊是「背景執行」
func pipelineRunsInBackground(_ blocks: [Block]) -> Bool

/// 整行有兩段以上
func pipelineIsLine(_ blocks: [Block]) -> Bool

/// 目前正在編輯的段（最後一段）在清單中的範圍：從最後一個連接拼塊的下一個位置，到結尾（不含最後的「背景執行」）
func activeSegmentRange(_ blocks: [Block]) -> Range<Int>

/// 實際交給 shell 執行的整行，不含最後的 &（背景執行由工作區處理）
func pipelineRunCommand(_ blocks: [Block]) -> String?

/// 有任何一塊是「刪除」
func pipelineIsDestructive(_ blocks: [Block]) -> Bool

/// 刪掉拼塊之後整理：不留下沒有作用的連接拼塊
func pipelineNormalized(_ blocks: [Block]) -> [Block]
```

### 組裝規則（請寫成一個 private 函式 `lineParts(_ blocks:) -> (head: String, trailer: String)?`，給 `pipelineCommand` 與 `pipelineRunCommand` 共用）
以下任何一項不符合就回傳 nil：
1. 「背景執行」只能是最後一塊（出現在其他位置 → nil）。
2. 每一段都不能是空的（所以連接拼塊不能在最前面、最後面，也不能連續兩個）。
3. 只有一段時：用 `segmentParts`。
4. 有兩段以上時，每一段的指令：
   - 這一段只有一塊，而且是「切換目錄」（`.changeDirectory`）→ 用這一塊的 `displayCommand`（例如 `cd /etc`），trailer 是空字串；`displayCommand` 是 nil → 整行 nil。
   - 這一段有「終端機裝置」（`kind.isTerminal`）→ nil。
   - 其他 → `segmentParts`（目錄堆疊、建立別名、顯示展開會自然得到 nil，不用另外處理）。
5. 最後一塊是「背景執行」時：任何一段的連接拼塊是 `.thenAlways`（`;`）→ nil（`&` 只會作用在最後一個 `;` 之後，容易誤會）；有「終端機裝置」→ nil。

組合方式：
- head：第一段的 head，之後每一段接 `" " + connectorSymbol + " " + head`。例如 `cd ; touch test42 && echo 'it worked' || echo 'it failed'`。
- trailer：每一段的 trailer 依序直接相接（trailer 本身以換行開頭）。

### 公開函式
- `pipelineRunCommand(blocks)`：`lineParts` 的 `head + trailer`。
- `pipelineCommand(blocks)`（名稱與參數不變，給畫面顯示與確認用）：`head`，最後一塊是「背景執行」時加上 `" &"`，再加 `trailer`。例如 `sleep 200 &`。
- 沒有連接拼塊、也沒有「背景執行」時，`pipelineCommand` 的結果必須和原本完全相同。

### `pipelineNormalized`
依序處理每一塊，建立新的清單：
- 連接拼塊：清單目前是空的，或前一塊已經是連接拼塊 → 丟掉這一塊。
- 「背景執行」：清單目前是空的，或前一塊是連接拼塊 → 丟掉這一塊。
- 其他：保留。
結尾的連接拼塊要**保留**（使用者可能正要接下一段）。

## 四、修改
- `pipelineIsWrite(blocks)`：改成「任何一段是寫入」。每一段的判斷和原本相同（第一塊 `isWrite`，或最後一塊 `isSink`）。
- `pipelineAcceptsInput(blocks)`：最後一塊是「背景執行」時一律 false；其他和原本相同。

請輸出完整的 `Pipeline.swift`，前一行寫 `// File: Pipeline.swift`。

【目前專案的檔案】
```swift
// File: Pipeline.swift
// File: Pipeline.swift
// 管線：把多個拼塊組成一條指令，以及跳脫用的小工具
import Foundation
import VisualTerminalCore

func escapeFind(_ s: String) -> String {
    var result = ""
    for ch in s {
        if "\\\\/.*[]^$".contains(ch) {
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
    guard !blocks.isEmpty else { return nil }
    if blocks.contains(where: { $0.kind.isTerminal }) && blocks.count != 1 { return nil }
    if blocks.contains(where: { $0.kind.isSession }) && blocks.count != 1 { return nil }
    var body = blocks
    var sink: Block? = nil
    if let last = blocks.last, last.kind.isSink {
        sink = last
        body = Array(blocks.dropLast())
        guard !body.isEmpty else { return nil }
        guard body[0].kind.isSource, !body[0].kind.isWrite else { return nil }
    } else {
        guard let first = blocks.first, first.kind.isSource else { return nil }
        if first.kind.isWrite {
            guard blocks.count == 1 else { return nil }
        } else {
            guard blocks.dropFirst().allSatisfy({ $0.kind.category == .filter }) else { return nil }
        }
    }
    if sink != nil {
        if body[0].kind.isWrite {
            guard body.count == 1 else { return nil }
        } else {
            guard body.dropFirst().allSatisfy({ $0.kind.category == .filter }) else { return nil }
        }
    } else if body[0].kind.isWrite {
        // already handled above
    }
    var commands: [String] = []
    for block in body {
        guard let cmd = block.command else { return nil }
        commands.append(cmd)
    }
    if let sink {
        guard let sinkCmd = sink.command else { return nil }
        commands.append(sinkCmd)
    }
    var result = commands.joined(separator: " | ")
    // 有 saveToFile 時，body 與 sink 之間是空白而非管線
    if let sink {
        let bodyCmds = body.compactMap { $0.command }
        guard bodyCmds.count == body.count else { return nil }
        guard let sinkCmd = sink.command else { return nil }
        result = bodyCmds.joined(separator: " | ") + " " + sinkCmd
    }
    if let first = body.first, let trailer = first.heredocTrailer {
        result += trailer
    }
    return result
}

func pipelineIsWrite(_ blocks: [Block]) -> Bool {
    guard let first = blocks.first else { return false }
    if first.kind.isWrite { return true }
    if let last = blocks.last, last.kind.isSink { return true }
    return false
}

/// 整條管線是「終端機裝置」：要用終端機裝置（pty）執行
func pipelineIsTerminal(_ blocks: [Block]) -> Bool {
    blocks.count == 1 && blocks[0].kind.isTerminal
}

/// 執行時保持鍵盤輸入開啟，讓使用者回答詢問：
/// 刪除（rm -i，或 rm 的別名是 rm -i）、執行別名（別名的內容可能會詢問）
func pipelineAcceptsInput(_ blocks: [Block]) -> Bool {
    blocks.contains { $0.kind == .remove || ($0.kind == .alias && $0.aliasMode == .run) }
}

func pipelineAction(_ blocks: [Block]) -> DirectoryAction? {
    guard blocks.count == 1 else { return nil }
    return blocks[0].directoryAction
}

func pipelineDisplay(_ blocks: [Block]) -> String? {
    if pipelineAction(blocks) != nil {
        return blocks.first?.displayCommand
    }
    return pipelineCommand(blocks)
}
```

【作答格式】
- 每個檔案一個 ```swift 程式碼區塊，區塊第一行寫 `// File: 檔名.swift`。
- 只輸出這次新增或修改的檔案，但每個輸出的檔案都必須是**完整內容**，不可省略（不要寫 `...` 或「其餘不變」）。
- 沒有輸出的檔案會保持原樣。
- 程式碼區塊之外可以有簡短說明。