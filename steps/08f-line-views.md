請讓 VisualTerminal 的畫面支援「一行多個指令」與「背景執行」（第 13 章）。**只修改這 4 個檔案**：`BlockCard.swift`、`PipelineEditorView.swift`、`OutputLogView.swift`、`WorkspaceView.swift`，其他檔案都不要動，也不要輸出。沒有提到的地方保持原樣。

`WorkspaceModel` 已經有：`func canMove(_ id: UUID, up: Bool) -> Bool`、`func clearBlocks()`、`func stopBackground(_ id: UUID)`、`func stopAll()`、`var hasBackground: Bool`。`LogEntry` 有 `background: Bool`。

## 一、BlockCard.swift
1. 上移按鈕的 `.disabled(…)` 改成 `.disabled(!model.canMove(block.id, up: true))`，下移改成 `.disabled(!model.canMove(block.id, up: false))`。
2. 連接拼塊與背景執行（`block.kind.isConnector || block.kind == .background`）的卡片底色改成 `Color.accentColor.opacity(0.15)`，其他仍是 `Color(nsColor: .textBackgroundColor)`。

## 二、PipelineEditorView.swift
1. 兩塊之間的 `arrow.down` 圖示：前後兩塊任何一塊是連接拼塊或「背景執行」時不顯示。
2. `ScrollView` 的上面加一列 `HStack`：`Text("拼塊").font(.headline)`、`Spacer()`、`Button("清空拼塊") { model.clearBlocks() }`（`.disabled(model.blocks.isEmpty)`、`.accessibilityIdentifier("clearBlocksButton")`）。
3. 加入新拼塊時自動捲到最後一塊：用 `ScrollViewReader` 包住 `ScrollView`，`BlockCard` 加上 `.id(block.id)`，`.onChange(of: model.blocks.count)` 在數量**變多**時 `proxy.scrollTo(最後一塊的 id, anchor: .bottom)`。

## 三、OutputLogView.swift（只改 `LogEntryView`）
1. 執行中的文字：`entry.background` 時顯示「背景執行中…」，其他仍是「執行中…」。
2. 停止按鈕：`entry.background` 時呼叫 `model.stopBackground(entry.id)`，其他仍是 `model.stop()`。
3. 輸入欄的條件改成 `entry.running && !entry.background && model.acceptsInput`。

## 四、WorkspaceView.swift
1. 中斷連線按鈕裡的 `for tab in tabs.tabs where tab.isRunning { tab.stop() }` 改成 `for tab in tabs.tabs { tab.stopAll() }`。
2. 分頁按鈕的圖示：`tab.isRunning` 顯示綠點（不變）；否則 `tab.hasBackground` 時顯示 `Image(systemName: "moon.fill")`（`.font(.system(size: 9))`、`.foregroundStyle(.green)`）；都不是才顯示 `terminal`。

請輸出完整的 4 個檔案，每個檔案前一行寫 `// File: 檔名`。
