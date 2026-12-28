import Foundation

/// 把使用者輸入的文字安全地放進遠端 shell 指令。
///
/// 拼塊裡使用者可以輸入搜尋字串、檔名等，這些都要經過 `ShellQuote.quote` 再組進指令，
/// 否則像 `error; rm -rf ~` 這樣的輸入會在遠端伺服器上被當成第二個指令執行。
public enum ShellQuote {
    /// 用單引號包起來；內容中的單引號改寫成 `'\''`。結果在 sh / bash / zsh 中都代表原本的字串。
    public static func quote(_ s: String) -> String {
        if !s.isEmpty, s.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "-_./:=@%+,".contains($0)) }) {
            return s  // 只含安全字元時不加引號，讓指令比較好讀
        }
        return "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    /// 組合指令名稱與參數（每個參數都會經過 quote）
    public static func command(_ name: String, _ args: [String]) -> String {
        ([name] + args.map(quote)).joined(separator: " ")
    }
}

extension ShellQuote {
    /// 路徑參數：和 `quote` 一樣安全，但保留開頭的 `~` 讓 shell 展開成家目錄。
    /// - `~` → `~`；`~/a b` → `~/'a b'`；其他路徑 → `quote(path)`
    /// - 只處理目前使用者的 `~`；`~other` 這類寫法當成一般檔名（加引號，不展開）
    public static func path(_ p: String) -> String {
        if p == "~" { return "~" }
        if p.hasPrefix("~/") {
            let rest = String(p.dropFirst(2))
            return rest.isEmpty ? "~/" : "~/" + quote(rest)
        }
        return quote(p)
    }
}

extension ShellQuote {
    /// 萬用字元路徑（第 9 章 `cp /etc/*.conf`、`rename … *.conf`，第 17 章 `ls File[0-9]*`）：
    /// `*`、`?` 與 `[ ]` 不加引號讓 shell 展開，其他部分和 `path` 一樣安全。
    /// - `/etc/*.conf` → `/etc/*.conf`；`~/my files/*.txt` → `~/'my files/'*.txt`；`$(id)*` → `'$(id)'*`
    /// - `[ ]` 裡只能有英文字母、數字、`_ . , -`、開頭的 `!` 或 `^`，以及 `[:upper:]` 這類分類；其他寫法（`[`、`[]`、`[a b]`）當成一般字元
    /// - 沒有萬用字元時結果和 `path` 相同
    public static func glob(_ p: String) -> String {
        var prefix = "", rest = Substring(p)
        if p == "~" { return "~" }
        if p.hasPrefix("~/") { prefix = "~/"; rest = rest.dropFirst(2) }
        var out = prefix, literal = ""
        while let ch = rest.first {
            if let wildcard = wildcard(at: rest) {
                if !literal.isEmpty { out += quote(literal); literal = "" }
                out += wildcard
                rest = rest.dropFirst(wildcard.count)
            } else {
                literal.append(ch)
                rest = rest.dropFirst()
            }
        }
        if !literal.isEmpty { out += quote(literal) }
        return out.isEmpty ? "''" : out
    }

    /// 是否含有 `glob` 會展開的萬用字元
    public static func hasWildcard(_ p: String) -> Bool { p.indices.contains { wildcard(at: p[$0...]) != nil } }

    /// 開頭的萬用字元：`*`、`?` 或完整的 `[…]`；不是萬用字元時是 nil
    private static func wildcard(at s: Substring) -> Substring? {
        guard let first = s.first else { return nil }
        if first == "*" || first == "?" { return s.prefix(1) }
        guard first == "[" else { return nil }
        return s.prefixMatch(of: /\[[!^]?(?:\[:[a-z]+:\]|[A-Za-z0-9_.,\-])+\]/)?.output
    }

    /// 用空白分開的多個字，每個字各自展開檔名（第 17 章 `echo *`、`echo file* *.txt`）。
    /// 和沒加引號的 shell 一樣，連續的空白與換行會變成一個空白；`$`、反引號、引號都照原樣顯示。
    public static func globWords(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).map { glob(String($0)) }.joined(separator: " ")
    }

    /// 把多行文字當成指令的輸入（here document，第 10 章 `cat > count.txt` 後面輸入的內容）。
    /// 回傳 `redirect`（接在第一個指令後面，例如 `<<'EOF'`）與 `trailer`（接在整行指令最後：換行＋內容＋結束記號）。
    /// 結束記號加引號，內容裡的 `$`、反引號都不會被展開；內容剛好有一行是 EOF 時改用 EOF1、EOF2…
    /// 用法：`"cat " + h.redirect + " > count.txt" + h.trailer`
    public static func heredoc(_ text: String) -> (redirect: String, trailer: String) {
        let body = text.isEmpty || text.hasSuffix("\n") ? text : text + "\n"
        let lines = Set(body.split(separator: "\n", omittingEmptySubsequences: false).map(String.init))
        var marker = "EOF", n = 0
        while lines.contains(marker) { n += 1; marker = "EOF\(n)" }
        return ("<<'\(marker)'", "\n" + body + marker)
    }
}

extension ShellQuote {
    /// `名稱=路徑` 形式的參數（第 11 章 `dd if=/dev/zero of=zeroes.txt`）。
    /// `=` 後面的 `~` 只有 bash 會展開（zsh、sh 不會），所以 `~` 一律寫成 `"$HOME"`：
    /// - `if=/dev/zero` → `if=/dev/zero`；`of=~/a b.txt` → `of="$HOME"/'a b.txt'`；`of=~` → `of="$HOME"`
    public static func operand(_ name: String, _ p: String) -> String {
        if p == "~" { return name + "=\"$HOME\"" }
        if p.hasPrefix("~/") {
            let rest = String(p.dropFirst(2))
            return name + "=\"$HOME\"/" + (rest.isEmpty ? "" : quote(rest))
        }
        return name + "=" + quote(p)
    }
}

extension ShellQuote {
    /// 雙引號包起來，只讓變數（`$NAME`、`${NAME}`）由 shell 代入（第 14 章 `echo "Hello $USER"`）。
    /// `$-`（目前的 shell 選項，第 18 章）後面是空白或結尾時也會代入；`US$-5` 照原樣。
    /// 其他都照原樣：`$(…)`、反引號、`\\`、`"`、`$5`、`${x:-…}` 會加反斜線，不會執行指令。
    public static func expanding(_ s: String) -> String {
        let u = Array(s.unicodeScalars)
        func isStart(_ c: Unicode.Scalar) -> Bool { c.isASCII && (c.properties.isAlphabetic || c == "_") }
        func isName(_ c: Unicode.Scalar) -> Bool { isStart(c) || ("0"..."9").contains(c) }
        var out = String.UnicodeScalarView()
        for (i, c) in u.enumerated() {
            switch c {
            case "\\", "\"", "`": out.append("\\")
            case "$":
                let next = i + 1 < u.count ? u[i + 1] : " "
                var variable = isStart(next)
                if next == "-" { variable = i + 2 >= u.count || u[i + 2].properties.isWhitespace }
                if next == "{", i + 2 < u.count, isStart(u[i + 2]), let end = u[(i + 2)...].firstIndex(where: { !isName($0) }) {
                    variable = u[end] == "}"
                }
                if !variable { out.append("\\") }
            default: break
            }
            out.append(c)
        }
        return "\"" + String(out) + "\""
    }
}

extension ShellQuote {
    /// `cut -f`、`cut -c` 的欄位清單（第 19 章）：`1`、`1,3`、`2-7`、`3-`、`-2`，從 1 開始，不能有空白
    public static func isColumnList(_ s: String) -> Bool {
        !s.isEmpty && s.split(separator: ",", omittingEmptySubsequences: false).allSatisfy { part in
            guard let m = part.wholeMatch(of: /([0-9]{0,6})(-?)([0-9]{0,6})/) else { return false }
            let from = Int(m.output.1), to = Int(m.output.3)
            if m.output.2.isEmpty { return (from ?? 0) >= 1 }
            return (from != nil || to != nil) && (from ?? 1) >= 1 && (to ?? .max) >= (from ?? 1)
        }
    }
}

extension ShellQuote {
    /// `find -exec` 的參數（第 20 章）：`{}` 代表找到的檔案，其他字元和 `path` 一樣安全。
    /// `{}` 與 `{}l` 不加引號，比較好讀；有其他特殊字元時整個加引號，find 仍然會代換裡面的 `{}`
    public static func placeholder(_ s: String) -> String {
        let plain = s.replacingOccurrences(of: "{}", with: "X")
        return path(plain) == plain ? s : path(s)
    }
}

extension ShellQuote {
    /// 帳號名稱（第 27 章 `id valentina`、`useradd valentina`）：小寫英文字母或 `_` 開頭，
    /// 之後是小寫英文字母、數字、`_`、`-`，最多 32 個字（Debian useradd 預設的規則）。
    /// 符合時不需要加引號，也不會被當成選項（不會是 `-` 開頭）。
    public static func isValidUserName(_ name: String) -> Bool {
        guard let first = name.unicodeScalars.first, name.unicodeScalars.count <= 32,
              ("a"..."z").contains(first) || first == "_" else { return false }
        return name.unicodeScalars.allSatisfy { ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "_" || $0 == "-" }
    }
}
