上一步你新增了 3 種拼塊的宣告（`copyBytes`、`byteDump`、`terminalDevice`），驗收通過。這一步替它們**組出指令**。**只修改 `BlockCommand.swift` 與 `Pipeline.swift`**，其他檔案都不要動，也不要輸出。原本的程式碼一律保持原樣，只加新的東西。

驗收標準是 Linux 課本 *Linux Fundamentals* 第 11 章（14 題）的練習，我會用程式**逐字比對**你組出的指令。

## 可以使用的 API（已完成，不要修改、不要自己實作）
```swift
// 模組 VisualTerminalCore
ShellQuote.quote("a b")              // → 'a b'（只含安全字元時不加引號）
ShellQuote.glob("/dev/sd*")          // → /dev/sd*（* ? 不加引號，其他和 path 相同）
ShellQuote.operand("if", "/dev/zero")  // → if=/dev/zero
ShellQuote.operand("of", "~/a b.txt")  // → of="$HOME"/'a b.txt'（= 後面的 ~ 不是每個 shell 都會展開，所以寫成 "$HOME"）

// Block.swift（上一步完成）
block.source: String        // 複製位元組的來源
block.path: String          // 複製位元組的目的地
block.count: Int            // 複製位元組的次數（copyBytes 預設 1）
block.blockSize: Int        // 複製位元組的區塊大小（預設 512）
block.byteFormat: ByteFormat   // .octal .character .hex
block.keepOpen: Bool        // 終端機裝置：保持開啟（預設 true）
block.cleanedPaths: [String]   // paths 去掉頭尾空白與空字串
kind.isTerminal: Bool       // 只有 terminalDevice 是 true
```

## 一、BlockCommand.swift
在 `var command` 的 `switch kind` 裡，**拿掉最後的**
```swift
        // 【Claude 準備】06a 先新增拼塊種類、06b 才寫指令：暫時讓新種類回傳 nil，06b 會拿掉這兩行
        default:
            return nil
```
換成下面 3 個 case：

### copyBytes（複製位元組，dd）
1. `src` = `source` 去掉頭尾空白；`dst` = `path` 去掉頭尾空白。
2. 下列任一情況回傳 `nil`：`src` 是空的、`dst` 是空的、`count < 1`、`blockSize < 1`、`dst` 以 `"/dev/"` 開頭（新手工具不寫入裝置）。
3. 回傳 `"dd " + ShellQuote.operand("if", src) + " " + ShellQuote.operand("of", dst) + " count=\(count) bs=\(blockSize)"`

| 欄位 | 指令 |
|---|---|
| source `/dev/zero`、path `zeroes.txt`、count 1、blockSize 100 | `dd if=/dev/zero of=zeroes.txt count=1 bs=100` |
| source `~/a b`、path `~/c` | `dd if="$HOME"/'a b' of="$HOME"/c count=1 bs=512` |
| path `/dev/sda` | `nil` |

### byteDump（位元組內容，od）
1. `cleaned = cleanedPaths`；空的回傳 `nil`。
2. `cmd = "od"`；`byteFormat` 是 `.character` 時加 `" -c"`，`.hex` 時加 `" -t x1"`，`.octal` 不加。
3. 有任何路徑以 `"-"` 開頭時加 `" --"`。
4. 加上 `" " + cleaned.map { ShellQuote.glob($0) }.joined(separator: " ")`。

| 欄位 | 指令 |
|---|---|
| paths `["zeroes.txt"]` | `od zeroes.txt` |
| paths `["a", "b c"]`、`.character` | `od -c a 'b c'` |
| paths `["-x"]`、`.hex` | `od -t x1 -- -x` |

### terminalDevice（終端機裝置）
回傳 `"tty; who am i"`；`keepOpen` 是 true 時後面再加 `"; sleep infinity"`。

| keepOpen | 指令 |
|---|---|
| true | `tty; who am i; sleep infinity` |
| false | `tty; who am i` |

## 二、Pipeline.swift
1. `pipelineCommand`：在函式**最前面**（`guard !blocks.isEmpty` 的下一行）加上：只要有任何一塊 `kind.isTerminal`，而且 `blocks.count != 1`，就回傳 `nil`（終端機裝置只能單獨使用，不能接過濾或存到檔案）。其他規則不變。
2. 在 `pipelineIsWrite` 的下面新增：
```swift
/// 整條管線是「終端機裝置」：要用終端機裝置（pty）執行
func pipelineIsTerminal(_ blocks: [Block]) -> Bool {
    blocks.count == 1 && blocks[0].kind.isTerminal
}
```
3. `escapeFind`、`escapeReplacement`、`pipelineIsWrite`、`pipelineAction`、`pipelineDisplay` 都不要改。

請輸出 2 個完整檔案，每個檔案前一行寫 `// File: 檔名.swift`。
