請替 VisualTerminal 新增 1 種拼塊與 1 組選項的**宣告**（第 21 章 regular expressions 用）。這一步**只修改這 2 個檔案**：`BlockKind.swift`、`BlockOptions.swift`。指令與畫面之後的步驟再做（其他檔案的 `switch` 已經有暫時的 `default`）。其他檔案都不要動，也不要輸出。

原本的程式碼（8 個分類、60 種拼塊、所有屬性、所有選項）一律**保持原樣**，只加新的東西。

## 一、BlockKind.swift
新增 1 個 case（加在 `case findFiles, …, calendar` 的下一行）：`case editFile`

| 屬性 | 值 |
|---|---|
| category | `.file` |
| isSource | true（加到 `isSource` 回傳 true 的清單最後） |
| isWrite | true（加到 `isWrite` 回傳 true 的清單最後） |
| title | 修改檔案內容（sed -i） |
| symbol | `pencil.and.list.clipboard` |
| summary | 直接在檔案裡取代文字，不用另外存檔 |

其他屬性都是 false，原本的寫法已經會回傳 false，不用改。

## 二、BlockOptions.swift
在檔案最後新增 1 個 enum，寫法和檔案裡的 `ErrorMode` 相同（`String, CaseIterable, Identifiable, Sendable`，有 `id` 與 `title`）：

| enum | case 與 title（依順序） |
|---|---|
| `RegexSyntax` | `basic` 基本（BRE）；`extended` 延伸（ERE）；`perl` Perl（PCRE） |

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
