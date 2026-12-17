請替 VisualTerminal 新增 6 種拼塊的**宣告**（第 19 章 filters 用）。這一步**只修改這 2 個檔案**：`BlockKind.swift`、`BlockOptions.swift`。指令、規則、畫面之後的步驟再做（其他檔案的 `switch` 已經有暫時的 `default`）。其他檔案都不要動，也不要輸出。

原本的程式碼（8 個分類、47 種拼塊、所有屬性、所有選項）一律**保持原樣**，只加新的東西。

## 一、BlockKind.swift
新增 6 個 case（加在 `case errorOutput, overwriteGuard` 的下一行）：
```swift
case cutColumns, translate, compareLines, tee, onlineUsers, networkInfo
```

| case | category | isSource | title | symbol | summary |
|---|---|---|---|---|---|
| `cutColumns` | `.filter` | false | 取出欄位（cut） | `rectangle.split.3x1` | 每一行只留下指定的欄位或字元 |
| `translate` | `.filter` | false | 轉換字元（tr） | `character.textbox` | 把字元換成別的、刪除，或把連續重複的變成一個 |
| `compareLines` | `.filter` | false | 比較清單（comm） | `arrow.left.arrow.right.square` | 和另一個檔案比較，找出相同或不同的行（兩邊都要先排序） |
| `tee` | `.filter` | false | 同時存檔（tee） | `arrow.triangle.branch` | 把中間的結果存到檔案，同時繼續往下傳 |
| `onlineUsers` | `.source` | true | 登入的使用者（who） | `person.2` | 列出目前登入這台伺服器的使用者 |
| `networkInfo` | `.source` | true | 網路設定 | `network` | 顯示網路介面與 IP 位址（ifconfig、ip） |

其他屬性（`isWrite`、`isSink`、`isNavigation`、`isTerminal`、`isSession`、`isAlone`、`isConnector`、`acceptsEmbedded`）對 6 種都是 false，原本的寫法已經會回傳 false，不用改。

新增一個屬性（放在 `isWrite` 的下面）：
```swift
/// 會寫入檔案，畫面上要顯示「寫入」。tee 是過濾拼塊，所以不能放在 isWrite（isWrite 的拼塊只能單獨一段）
var writesFile: Bool {
    isWrite || self == .tee
}
```

## 二、BlockOptions.swift
在檔案最後新增 6 個 enum，寫法和檔案裡的 `ErrorMode` 相同（`String, CaseIterable, Identifiable, Sendable`，有 `id` 與 `title`）：

| enum | case 與 title（依順序） |
|---|---|
| `TranslateMode` | `replace` 換成；`delete` 刪除（-d）；`keep` 只保留（-cd）；`squeeze` 合併重複（-s） |
| `CompareMode` | `all` 全部（三欄）；`common` 兩邊都有（-12）；`onlyInput` 只在前面的結果（-23）；`onlyFile` 只在檔案（-13） |
| `NetworkTool` | `ifconfig` ifconfig；`ip` ip addr |
| `CountMode` | `lines` 行數（-l）；`words` 字數（-w）；`bytes` 位元組（-c）；`all` 全部 |
| `UniqueMode` | `sorted` 排序並去除重複（sort -u）；`adjacent` 去除相鄰的重複（uniq）；`counted` 計算次數（uniq -c） |
| `ContextMode` | `none` 只有符合的行；`after` 加上後面（-A）；`before` 加上前面（-B）；`both` 前後都加（-C） |

請輸出完整的 2 個檔案，每個檔案前一行寫 `// File: 檔名`（檔案內容裡不要再重複這一行）。
