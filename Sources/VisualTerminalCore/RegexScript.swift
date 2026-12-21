import Foundation

/// sed 與 rename 的取代語法 `s/正規表示式/取代/旗標`（第 21 章）。
/// 正規表示式與取代照原樣放進去（可以用 `&`、`\\1`、`$`），分隔字元用第一個兩邊都沒有用到的字元，
/// 例如找 `a/b` 時改用 `s|a/b|x|`，所以使用者不用自己跳脫 `/`。
public enum RegexScript {
    public static let delimiters: [Character] = ["/", "|", ":", "_", "#", ",", "!", "@", "%", "~"]

    /// 沒有可用的分隔字元、正規表示式是空的、或有換行時是 nil
    public static func substitution(_ pattern: String, _ replacement: String, flags: String = "") -> String? {
        guard !pattern.isEmpty, !pattern.contains("\n"), !replacement.contains("\n"),
              flags.allSatisfy({ "gIi".contains($0) }),
              let d = delimiters.first(where: { !pattern.contains($0) && !replacement.contains($0) }) else { return nil }
        return "s\(d)\(pattern)\(d)\(replacement)\(d)\(flags)"
    }
}
