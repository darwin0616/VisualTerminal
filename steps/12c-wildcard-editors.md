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
