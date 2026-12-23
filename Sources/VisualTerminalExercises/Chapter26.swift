import Foundation
import VisualTerminalCore

private func lines(_ s: String) -> [String] { s.split(separator: "\n").map(String.init) }
private func save(_ name: String, _ script: String) -> ExerciseStep { .run("cat <<'EOF' > \(name)\n\(script)\nEOF") }
private func ask(_ name: String, _ answers: String...) -> ExerciseStep { .runWithInput("bash \(name)", input: answers.map { $0 + "\n" }.joined()) }

private let sumScript = """
#!/bin/bash
echo -n "Enter a number : "
read n1
echo -n "Enter another number : "
read n2
let sum="$n1+$n2"
let pro="$n1*$n2"
echo -e "Sum\\t: $n1 + $n2 = $sum"
echo -e "Product\\t: $n1 * $n2 = $pro"
"""
private func rangeCheck(_ n: String, _ prompt: String) -> String {
    "echo -n \"\(prompt) : \"\nread \(n)\nif [ $\(n) -lt 1 -o $\(n) -gt 100 ]\nthen\necho Wrong number...\nexit 1\nfi"
}
private let rangeScript = "#!/bin/bash\n" + rangeCheck("n1", "Enter a number between 1 and 100") + "\n" + rangeCheck("n2", "Enter another number between 1 and 100")
    + "\nlet sum=\"$n1+$n2\"\nlet pro=\"$n1*$n2\"\necho -e \"Sum\\t: $n1 + $n2 = $sum\"\necho -e \"Product\\t: $n1 * $n2 = $pro\""
private let congratsScript = rangeScript + "\nif [ $sum -eq $pro ]\nthen echo Congratulations $sum == $pro\nfi"
private let animalsScript = """
#!/bin/bash
#
# Wild Animals Case Insensitive Helpdesk Advice
if shopt -q nocasematch; then
nocase=yes;
else
nocase=no;
shopt -s nocasematch;
fi
echo -n "What animal did you see ? "
read animal
case $animal in
"lion" | "tiger")
echo "You better start running fast!"
;;
"cat")
echo "Let that mouse go..."
;;
"dog")
echo "Don't worry, give it a cookie."
;;
"chicken" | "goose" | "duck" )
echo "Eggs for breakfast!"
;;
*)
echo "You discovered an unknown animal, name it!"
;;
esac
if [ $nocase = yes ] ; then
shopt -s nocasematch;
else
shopt -u nocasematch;
fi
"""

/// linuxfun 第 26 章 more scripting（練習 26.6）。每一題都寫一個 script，用「輸入文字」存成檔案，用「執行 script」執行，
/// 執行時在輸出紀錄下方輸入回答（read）。沒有新拼塊。在家目錄建立 more/，結束時刪除。
public let chapter26 = Chapter(
    number: 26,
    title: "more scripting",
    setup: "test ! -e more && mkdir more",
    teardown: "rm -rf more",
    exercises: [
        Exercise(1, "Write a script that asks for two numbers, and outputs the sum and product (as shown here).", zh: "script 詢問兩個數字，輸出和與積。",
                 book: sumScript,
                 steps: [.cd(.path("more")), save("sum.bash", sumScript), ask("sum.bash", "5", "2")],
                 note: "執行時依序輸入 5、2（兩次 read）") { c in
            let out = c.results[2].output
            return expect(out.contains("Sum\t: 5 + 2 = 7") && out.contains("Product\t: 5 * 2 = 10"), out)
        },
        Exercise(2, "Improve the previous script to test that the numbers are between 1 and 100, exit with an error if necessary.", zh: "檢查兩個數字都在 1 到 100 之間，不是的話結束並回傳錯誤。",
                 book: "echo -n \"Enter a number between 1 and 100 : \"\nread n1\nif [ $n1 -lt 1 -o $n1 -gt 100 ]\nthen\necho Wrong number...\nexit 1\nfi",
                 steps: [save("sum.bash", rangeScript), ask("sum.bash", "5", "2"), .mayFail(ask("sum.bash", "500")), .mayFail(ask("sum.bash", "5", "0"))],
                 note: "課本只寫第一個數字的檢查，這裡兩個數字都檢查。依序試：5、2 正常；500 第一個就錯；5、0 第二個錯") { c in
            let r = c.results
            return expect(r[1].output.contains("Sum\t: 5 + 2 = 7") && r[1].exitCode == 0, r[1].output)
                + expect(r[2].output.contains("Wrong number...") && !r[2].output.contains("another") && r[2].exitCode == 1, r[2].output)
                + expect(r[3].output.contains("Wrong number...") && !r[3].output.contains("Sum") && r[3].exitCode == 1, r[3].output)
        },
        Exercise(3, "Improve the previous script to congratulate the user if the sum equals the product.", zh: "和等於積時恭喜使用者。",
                 book: "if [ $sum -eq $pro ]\nthen echo Congratulations $sum == $pro\nfi",
                 steps: [save("sum.bash", congratsScript), ask("sum.bash", "2", "2"), ask("sum.bash", "5", "2")],
                 note: "2 + 2 和 2 * 2 都是 4") { c in
            expect(c.results[1].output.contains("Congratulations 4 == 4") && !c.results[2].output.contains("Congratulations"), "\(c.results[1].output) / \(c.results[2].output)")
        },
        Exercise(4, "Write a script with a case insensitive case statement, using the shopt nocasematch option. The nocasematch option is reset to the value it had before the scripts started.",
                 zh: "用 shopt nocasematch 讓 case 不分大小寫，結束前把選項還原。",
                 book: "（見 26.7 第 4 題）",
                 steps: [save("animals.bash", animalsScript), ask("animals.bash", "LION"), ask("animals.bash", "Dog"), ask("animals.bash", "unicorn")],
                 note: "課本解答最後寫 [ nocase = yes ]（少了 $，永遠不成立），這裡改成 [ $nocase = yes ]；省略了 liger、babelfish 兩種動物") { c in
            let r = c.results
            return expect(r[1].output.contains("You better start running fast!") && r[2].output.contains("give it a cookie") && r[3].output.contains("unknown animal"), "\(r.map(\.output))")
        },
        Exercise(5, "Take a look at Linux system scripts in /etc/init.d and try to understand them. Where does execution of a script start? There are also some hidden scripts in ~.",
                 zh: "看看 /etc/init.d 裡的系統 script：從哪裡開始執行？家目錄裡也有隱藏的 script。",
                 book: "（沒有解答）",
                 steps: [.run("ls /etc/init.d"), .run("cat /etc/init.d/ssh | grep -F -- 'case \"$1\" in'"), .cd(.parent), .run("ls -a")],
                 note: "測試伺服器沒有 samba，改看 ssh：前面都是函式定義，從 case \"$1\" in 開始依參數（start、stop…）執行。家目錄的 .bashrc、.profile 第 30 章會講") { c in
            let r = c.results
            return expect(lines(r[0].output).contains("ssh") && lines(r[1].output) == ["case \"$1\" in"], "\(r[0].output) / \(r[1].output)")
                + expect(Set(lines(r[3].output)).isSuperset(of: [".bashrc", ".profile"]), r[3].output)
        },
    ]
)
