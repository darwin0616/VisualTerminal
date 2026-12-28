// File: BlockSubControls.swift
// 【Claude 修正】從 BlockControls.swift 原封不動搬過來的子畫面（取代／修改檔案內容共用的 sed 欄位、尋找檔案）。
// BlockControls.swift 太大時，inkling 單步的 prompt 會超過 GPU 記憶體（Metal OOM），所以拆成兩個檔案。
import SwiftUI

extension BlockCard {
    @ViewBuilder
    var sedControls: some View {
        TextField("找", text: binding(\.text))
            .textFieldStyle(.roundedBorder)
            .accessibilityIdentifier("sedFindField")
        TextField("取代成", text: binding(\.replacement))
            .textFieldStyle(.roundedBorder)
            .accessibilityIdentifier("sedReplaceField")
        Toggle("每一行的每一個都換（g）", isOn: binding(\.replaceAll))
        Toggle("不分大小寫（I）", isOn: binding(\.replaceIgnoreCase))
        Toggle("使用正規表示式", isOn: binding(\.replaceRegex))
        if block.replaceRegex {
            Picker("種類", selection: binding(\.regexSyntax)) {
                ForEach(RegexSyntax.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            if block.regexSyntax == .perl {
                Text("sed 不支援 Perl，請選基本或延伸。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                // 【Claude 修正】畫面上要一個反斜線，Swift 字串裡寫兩個（原本寫了四個）
                Text(". 任何字元、^ 行首、$ 行尾；換成裡的 & 是找到的文字。基本：\\(…\\) 分組、\\{2,3\\} 次數；延伸：(…)、{2,3}。分組用 \\1、\\2 引用。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    var findControls: some View {
        pathList("從哪裡開始找，例如 ~、/etc（留空是目前位置）", addTitle: "加入位置")
        TextField("名稱，例如 *.conf（留空是全部）", text: binding(\.text))
            .textFieldStyle(.roundedBorder)
            .accessibilityIdentifier("findNameField")
        Toggle("不分大小寫（-iname）", isOn: binding(\.ignoreCase))
        Toggle("名稱不加引號，讓 shell 先展開", isOn: binding(\.expandPattern))
        if block.expandPattern {
            Text("目前位置有符合的檔案時，shell 會先換成那些檔名，結果會不同，甚至語法錯誤。一般不要打開。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        Picker("類型", selection: binding(\.findType)) {
            ForEach(FindType.allCases, id: \.self) { mode in
                Text(mode.title).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        Picker("修改時間", selection: binding(\.findTimeMode)) {
            ForEach(FindTimeMode.allCases, id: \.self) { mode in
                Text(mode.title).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        if block.findTimeMode == .dates {
            Toggle("晚於", isOn: binding(\.useStart))
            if block.useStart {
                DatePicker("晚於", selection: binding(\.startTime), displayedComponents: [.date, .hourAndMinute])
            }
            Toggle("不晚於", isOn: binding(\.useEnd))
            if block.useEnd {
                DatePicker("不晚於", selection: binding(\.endTime), displayedComponents: [.date, .hourAndMinute])
            }
        }
        if block.findTimeMode == .files {
            TextField("比這個檔案新（-newer）", text: binding(\.newerFile))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("newerFileField")
            TextField("不比這個檔案新（! -newer）", text: binding(\.olderFile))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("olderFileField")
        }
        Picker("對每個檔案", selection: binding(\.findAction)) {
            ForEach(FindAction.allCases, id: \.self) { mode in
                Text(mode.title).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        if block.findAction == .copy || block.findAction == .move {
            TextField(block.findAction == .copy ? "複製到哪個目錄，例如 ~/backup" : "移到哪個目錄，或新檔名，例如 {}l", text: binding(\.path))
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("findTargetField")
            Text("{} 代表找到的檔案（包含路徑），例如 {}l 會把 one.htm 改名成 one.html。沒有 {} 時當成目錄，目錄要先存在。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        if block.findAction != .list {
            Toggle("逐一詢問（-ok）：執行時在輸出紀錄下方回答 y 或 n", isOn: binding(\.askEach))
            Text("執行前會先列出找到的檔案。目錄要用「類型」排除，cp 與 rm 不能處理目錄。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
