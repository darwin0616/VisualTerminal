請讓 VisualTerminal 的工作區支援「錯誤訊息」「保護檔案」（第 18 章用）。**只修改 `WorkspaceModel.swift`**，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

## 1. 保護檔案
1. 在 `var nounset = false` 的下一行新增 `var noclobber = false`。
2. `executeDirectoryAction` 的 `switch action` 最後有一個暫時的分支（註解寫著「【Claude 暫時】」），把註解和 `default` 整段拿掉，換成 `case .noclobber(let on):`，寫法和 `case .nounset` 相同：呼叫 `shell.setNoclobber(on)`，輸出的文字是：
   - 開啟：`"之後存到已經存在的檔案時會顯示錯誤，不會覆蓋\n"`
   - 關閉：`"存到已經存在的檔案時會直接覆蓋\n"`
3. `nounset = shell.nounset` 的下一行加 `noclobber = shell.noclobber`。

## 2. 加入「錯誤訊息」
`add(_:)` 裡，`if kind == .background { … }` 整段的後面、`let range = activeSegmentRange(blocks)` 的前面加：
```swift
// 錯誤訊息：接在目前這一段最後一個指令後面（存到檔案的前面）；那裡已經有一塊時換掉
if kind == .errorOutput {
    let active = activeSegmentRange(blocks)
    var index = active.upperBound
    if index > active.lowerBound, blocks[index - 1].kind.isSink { index -= 1 }
    guard index > active.lowerBound else { return }
    if blocks[index - 1].kind == .errorOutput {
        blocks[index - 1] = block
    } else if blocks[index - 1].kind.acceptsErrorOutput {
        blocks.insert(block, at: index)
    }
    return
}
```

## 3. 換掉前面的拼塊時
`add(_:)` 的最後一行 `blocks = before + adding(block, to: Array(blocks[range])) + after` 改成：
```swift
// 換掉的資料來源不能接「錯誤訊息」時，把它一起拿掉
blocks = pipelineNormalized(before + adding(block, to: Array(blocks[range])) + after)
```

請輸出完整的 `WorkspaceModel.swift`，前一行寫 `// File: WorkspaceModel.swift`（檔案內容裡不要再重複這一行）。
