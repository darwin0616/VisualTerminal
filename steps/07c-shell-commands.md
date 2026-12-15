前兩步完成了 4 種新拼塊（`splitArguments`、`commandType`、`alias`、`traceExpansion`）的宣告與欄位。這一步組出它們的 **shell 指令**，並替「輸入文字」「刪除」加上新選項。**只修改 `BlockCommand.swift`**，其他檔案都不要動，也不要輸出。

指令必須**逐字**照下面的規定（之後用第 12 章的練習逐字比對）。原本其他拼塊的指令一律**保持原樣**。

## 可以使用的 API（已完成，不要修改）
```swift
ShellQuote.quote(_ s: String) -> String                 // 需要時加單引號（"Hello" 不變，"A B  C" → 'A B  C'）
ShellSession.isValidAliasName(_ name: String) -> Bool   // 英文字母、數字、_ . + -，不以 - 開頭
// Block 的欄位
text, paths, cleanedPaths, recursive, force
noNewline, interpretEscapes, useBinEcho, interactive, commandTypeMode, aliasMode, aliasName, aliasValue, traceOn
```

## 一、拿掉暫時的 default
`switch kind` 最後有一行暫時的 `default: return nil`（上面有註解），把它和註解刪掉，改成下面 4 種新拼塊的分支（`switch` 要列出全部 33 種）。

## 二、修改 2 種現有拼塊

### 1. `.text`（輸入文字）：單行時加選項
多行（`cat <<'EOF'`）的部分不變。單行原本是 `return "echo " + ShellQuote.quote(trimmed)`，改成：
```swift
var cmd = useBinEcho ? "/bin/echo" : "echo"
if noNewline { cmd += " -n" }
if interpretEscapes { cmd += " -e" }
return cmd + " " + ShellQuote.quote(trimmed)
```
| 設定 | 指令 |
|---|---|
| `Hello` | `echo Hello` |
| `Hello`、不換行 | `echo -n Hello` |
| `4+4\t=8\n10+14\t=24`、解讀跳脫字元 | `echo -e '4+4\t=8\n10+14\t=24'` |
| `Hello`、/bin/echo | `/bin/echo Hello` |
| 全部勾選 | `/bin/echo -n -e Hello` |

### 2. `.remove`（刪除）：逐一詢問
原本的 `var cmd = "rm"` 與三行 `-rf`／`-r`／`-f` 改成（`interactive` 時不加 `-f`，因為 `-f` 是不詢問）：
```swift
var cmd = "rm"
if interactive { cmd += recursive ? " -ri" : " -i" }
else if recursive && force { cmd += " -rf" }
else if recursive { cmd += " -r" }
else if force { cmd += " -f" }
```
後面（`--`、路徑）不變。例：`testfile`、逐一詢問 → `rm -i testfile`。

## 三、4 種新拼塊

### 1. `.splitArguments`（拆解參數）
參數**照使用者寫的原樣**放進指令（要讓 shell 處理引號，所以不能用 ShellQuote）；為了安全，含有會執行其他指令的符號時不組指令。
```swift
case .splitArguments:
    let raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !raw.isEmpty else { return nil }
    for bad in ["`", "$(", ";", "|", "&", "<", ">", "\n"] where raw.contains(bad) { return nil }
    return "printf '[%s]\\n' " + raw
```
| text | 指令 |
|---|---|
| `'/etc/cron/cron.allow' 'file 42.txt' "file 33.txt"` | `printf '[%s]\n' '/etc/cron/cron.allow' 'file 42.txt' "file 33.txt"` |
| `a; rm x` | nil |

### 2. `.commandType`（指令類型）
名稱在 `cleanedPaths`；任何一個以 `-` 開頭時不組指令。
```swift
case .commandType:
    let cleaned = cleanedPaths
    guard !cleaned.isEmpty, !cleaned.contains(where: { $0.hasPrefix("-") }) else { return nil }
    let names = cleaned.map { ShellQuote.quote($0) }.joined(separator: " ")
    switch commandTypeMode {
    case .type: return "type " + names
    case .all: return "type -a " + names
    case .which: return "which " + names
    }
```
例：`tac` → `type tac`；`echo`、全部 → `type -a echo`；`cat`、`passwd`、程式位置 → `which cat passwd`。

### 3. `.alias`（別名）
建立、移除由工作階段處理（`directoryAction`），這裡回傳 nil。
```swift
case .alias:
    let name = aliasName.trimmingCharacters(in: .whitespaces)
    switch aliasMode {
    case .list:
        return "alias"
    case .query:
        guard ShellSession.isValidAliasName(name) else { return nil }
        return "alias " + name
    case .run:
        guard ShellSession.isValidAliasName(name) else { return nil }
        return name
    case .define, .remove:
        return nil
    }
```

### 4. `.traceExpansion`（顯示展開）
由工作階段處理：
```swift
case .traceExpansion:
    return nil
```

請輸出完整的 `BlockCommand.swift`，前一行寫 `// File: BlockCommand.swift`。
