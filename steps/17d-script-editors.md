VisualTerminal 新增了 2 種拼塊：`changeMode`（變更權限，chmod）與 `runScript`（執行 script）。欄位與選項都已經有了：
- `changeMode`：`paths`（檔案清單，可以用萬用字元）、`modeWho: ModeWho`、`modeOperation: ModeOperation`、`modeRead`、`modeWrite`、`modeExecute`
- `runScript`：`path: String`、`scriptMode: ScriptMode`（`direct`、`bash`、`trace`、`source`、`dot`）
- 3 個 enum 都有 `title`，`CaseIterable`

**只修改 `BlockControls.swift`**，其他檔案都不要動，也不要輸出。沒有提到的程式碼（包括註解，特別是【Claude 修正】）一律保持原樣。

把參數畫面主要的 `switch block.kind` 最後暫時的 `default:`（標了【Claude 暫時】的那 2 行）換成下面 2 個 case。寫法照檔案裡既有的拼塊（`pathList`、`binding(\.欄位)`、`.textFieldStyle(.roundedBorder)`、說明用 `.font(.caption)` 與 `.foregroundStyle(.secondary)`）：

## 一、`case .changeMode:`
1. `pathList("檔名，例如 first.bash、*.sh", addTitle: "加入檔案")`
2. 選單「誰」（`\.modeWho`，`ForEach(ModeWho.allCases, id: \.self)`，`Text(mode.title).tag(mode)`，預設樣式）
3. 選單「動作」（`\.modeOperation`，`ModeOperation`，`.pickerStyle(.segmented)`）
4. 3 個開關：「讀取（r）」`\.modeRead`、「寫入（w）」`\.modeWrite`、「執行（x）」`\.modeExecute`
5. 說明：「script 要先加上執行權限（+x），才能用 ./檔名 執行。」

## 二、`case .runScript:`
1. 文字欄位「script 的檔名，例如 first.bash」（`\.path`，`.textFieldStyle(.roundedBorder)`，`.accessibilityIdentifier("scriptPathField")`）
2. 選單「執行方式」（`\.scriptMode`，`ScriptMode`，預設樣式，`.accessibilityIdentifier("scriptModePicker")`）
3. 說明（依 `block.scriptMode`）：
   - `direct`：「要先用「變更權限」加上執行（+x）；第一行的 #! 決定用哪個 shell 執行。」
   - `bash`：「不需要執行權限，也不看第一行的 #!。」
   - `trace`：「不需要執行權限；每一行執行前，先顯示展開後的指令（+ 開頭，註解不會顯示）。」
   - `source`、`dot`：「在目前的 shell 執行：script 設定的變數、cd 到的位置都會留下來。」

請輸出完整的 1 個檔案，前一行寫 `// File: BlockControls.swift`（檔案內容裡不要再重複這一行）。
