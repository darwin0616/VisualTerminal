請替 VisualTerminal 新增 2 種拼塊與 3 組選項的**宣告**（第 23 章 scripting introduction 用）。這一步**只修改這 2 個檔案**：`BlockKind.swift`、`BlockOptions.swift`。指令與畫面之後的步驟再做（其他檔案的 `switch` 已經有暫時的 `default`）。其他檔案都不要動，也不要輸出。

原本的程式碼（8 個分類、61 種拼塊、所有屬性、所有選項）一律**保持原樣**，只加新的東西。

## 一、BlockKind.swift
新增 2 個 case（加在 `case editFile` 的下一行）：`case changeMode, runScript`

| 屬性 | changeMode | runScript |
|---|---|---|
| category | `.file` | `.shell` |
| isSource | true | true |
| isWrite | true | false |
| title | 變更權限（chmod） | 執行 script |
| symbol | `lock.open` | `scroll` |
| summary | 讓檔案可以執行（+x），或改變誰可以讀寫 | 執行寫好的 script，或用 source 讓它改變目前的 shell |

- `category`：在 `case .editFile: return .file` 的下一行加 `case .changeMode: return .file` 與 `case .runScript: return .shell`。
- `isSource`：兩個都加到回傳 true 的清單最後（`.editFile` 的後面）。
- `isWrite`：只把 `.changeMode` 加到回傳 true 的清單最後（`.editFile` 的後面）。
- `title`、`symbol`、`summary`：各加 2 行。

其他屬性都是 false，原本的寫法已經會回傳 false，不用改。

## 二、BlockOptions.swift
在檔案最後新增 3 個 enum，寫法和檔案裡的 `RegexSyntax` 相同（`String, CaseIterable, Identifiable, Sendable`，有 `id` 與 `title`）：

| enum | case 與 title（依順序） |
|---|---|
| `ModeWho` | `unspecified` 不指定；`user` 自己（u）；`group` 群組（g）；`others` 其他人（o）；`all` 所有人（a） |
| `ModeOperation` | `add` 加上（+）；`remove` 拿掉（-）；`assign` 設成（=） |
| `ScriptMode` | `direct` 直接執行（./檔名）；`bash` 用 bash 執行（bash 檔名）；`trace` 追蹤每一行（bash -x）；`source` 在目前的 shell 執行（source）；`dot` 在目前的 shell 執行（.） |

另外：
- `ModeWho` 多一個 `var letter: String`：`unspecified` 是 `""`，其他依序是 `"u"`、`"g"`、`"o"`、`"a"`。
- `ModeOperation` 多一個 `var symbol: String`：依序是 `"+"`、`"-"`、`"="`。

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
