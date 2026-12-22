// 階段 18：在畫面上用「執行 script」的參數與執行中輸入回答做 linuxfun 第 25 章的代表性練習並截圖
// （測試 SSH 伺服器 127.0.0.1:2222，tester / tester；只建立 ~/reverse.bash、~/check.bash，結束時刪除）
import XCTest

final class Chapter25Tour: XCTestCase {
    var app: XCUIApplication!
    var window: XCUIElement!

    @MainActor
    func testChapter25Tour() throws {
        let restoreInput = InputSource.useABC()
        defer { restoreInput() }

        app = XCUIApplication()
        app.launch()
        app.activate()
        window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 10))
        type("127.0.0.1", into: window.textFields.element(boundBy: 0))
        type("2222", into: window.textFields.element(boundBy: 1))
        type("tester", into: window.textFields.element(boundBy: 2))
        type("tester", into: window.secureTextFields.element(boundBy: 0))
        window.buttons["連線"].click()
        if app.buttons["信任並連線"].waitForExistence(timeout: 5) { app.buttons["信任並連線"].click() }
        XCTAssertTrue(window.buttons["addTabButton"].waitForExistence(timeout: 20), "沒有分頁列")
        waitCwd("~")
        sleep(1)

        // 25.7 第 1 題：傳參數給 script
        reset()
        addText("#!/bin/bash\necho $4 $3 $2 $1", index: 0)
        save("reverse.bash")
        reset()
        tap(palette("執行 script"))
        type("reverse.bash", into: window.textFields["scriptPathField"])
        choose("用 bash 執行（bash 檔名）", in: "scriptModePicker")
        for (i, word) in ["one", "two", "three", "four"].enumerated() {
            if i > 0 { tap(window.buttons["加入參數"].firstMatch) }
            type(word, into: field("參數，例如 one、*.txt", index: i))
        }
        expectPreview("bash reverse.bash one two three four")
        runPipeline()
        shot("116-第25章第1題：傳參數給 script，倒過來輸出")

        // 第 3 題：script 用 read 詢問檔名，執行時在輸出紀錄下方回答
        reset()
        addText("#!/bin/bash\necho -n \"Enter a filename: \"\nread file\nif [ -w \"$file\" ]\nthen echo \"$file is writable\"\nelse echo \"$file is not writable\"\nfi", index: 0)
        save("check.bash")
        reset()
        tap(palette("執行 script"))
        type("check.bash", into: window.textFields["scriptPathField"])
        choose("用 bash 執行（bash 檔名）", in: "scriptModePicker")
        runPipeline(wait: 1)
        let input = window.textFields["inputField"]
        XCTAssertTrue(input.waitForExistence(timeout: 10), "script 執行中沒有輸入欄")
        shot("117-第25章第3題：script 用 read 詢問檔名")
        input.click()
        input.typeText("reverse.bash\r")
        sleep(2)
        XCTAssertFalse(input.exists, "回答後輸入欄應該消失")
        // 輸入的 " 沒有被換成彎引號（“ ”），script 才會正確判斷
        let ok = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", "reverse.bash is writable", "reverse.bash is writable")
        XCTAssertTrue(window.staticTexts.matching(ok).firstMatch.exists, "script 應該輸出 reverse.bash is writable（引號被自動替換時會變成 not writable）")
        let curly = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", "“", "“")
        XCTAssertFalse(window.staticTexts.matching(curly).firstMatch.exists, "輸出紀錄裡不應該有彎引號")
        shot("118-第25章第3題：輸入檔名後的結果")

        // 清理練習檔
        reset()
        tap(palette("刪除", excluding: "刪除空目錄"))
        type("reverse.bash", into: field("要刪除的檔案或目錄"))
        tap(window.buttons["加入"].firstMatch)
        type("check.bash", into: field("要刪除的檔案或目錄", index: 1))
        expectPreview("rm reverse.bash check.bash")
        runPipeline(wait: 1)
        confirm("刪除")
        window.buttons["disconnectButton"].click()
    }

    /// 把拼塊區的內容存到檔案（加入「存到檔案」、執行、確認）
    @MainActor private func save(_ path: String) {
        tap(palette("存到檔案"))
        type(path, into: field("檔案路徑，例如 count.txt、~/backup.txt"))
        runPipeline(wait: 1)
        confirm("執行")
    }

    @MainActor private func choose(_ item: String, in picker: String) {
        let byID = window.popUpButtons[picker]
        reveal(byID)
        (byID.exists ? byID : window.popUpButtons.firstMatch).click()
        app.menuItems[item].click()
        usleep(300_000)
    }

    /// 加入「讀取檔案」並填入路徑
    @MainActor private func read(_ path: String) {
        tap(palette("讀取檔案"))
        type(path, into: field("檔案路徑，例如 /etc/passwd、~/logs/*.log"))
    }

    /// 打開最後一個標題以 title 開頭的選項
    @MainActor private func toggle(_ title: String) {
        let boxes = window.checkBoxes.matching(NSPredicate(format: "label BEGINSWITH %@ OR title BEGINSWITH %@", title, title))
        XCTAssertTrue(boxes.firstMatch.waitForExistence(timeout: 5), "找不到選項 \(title)")
        tap(boxes.element(boundBy: boxes.count - 1))
    }

    @MainActor private func expectPreview(_ command: String) {
        let p = NSPredicate(format: "label == %@ OR value == %@", command, command)
        XCTAssertTrue(window.staticTexts.matching(p).firstMatch.exists, "指令預覽應該是 \(command)")
    }

    /// 加入「輸入文字」並填入內容；index 是第幾個輸入文字拼塊
    @MainActor private func addText(_ text: String, index: Int) {
        tap(palette("輸入文字"))
        let view = window.textViews.element(boundBy: index)
        reveal(view)
        view.click()
        view.typeText(text)
    }

    @MainActor private func tap(_ e: XCUIElement) {
        reveal(e)
        e.click()
    }

    @MainActor private func reset() {
        let clear = window.buttons["clearBlocksButton"]
        if clear.isEnabled { clear.click() }
        usleep(300_000)
    }

    @MainActor private func runPipeline(wait: UInt32 = 2) {
        window.buttons["執行"].click()
        sleep(wait)
    }

    @MainActor private func confirm(_ title: String) {
        let sheetButton = app.sheets.buttons[title]
        if sheetButton.exists { sheetButton.click() } else {
            app.dialogs.buttons[title].exists ? app.dialogs.buttons[title].click() : app.buttons[title].firstMatch.click()
        }
        sleep(2)
    }

    @MainActor private func field(_ placeholder: String, index: Int = 0) -> XCUIElement {
        window.textFields.matching(NSPredicate(format: "placeholderValue == %@", placeholder)).element(boundBy: index)
    }

    @MainActor private func waitCwd(_ display: String) {
        let want = "目前位置：" + display
        let label = window.staticTexts.matching(identifier: "cwdLabel").firstMatch
        for _ in 0..<50 {
            if (label.label + " " + String(describing: label.value ?? "")).contains(want) { return }
            usleep(200_000)
        }
        XCTFail("目前位置應該是 \(display)，實際：\(label.label) \(String(describing: label.value))")
    }

    @MainActor private func segment(_ title: String) -> XCUIElement {
        let radio = window.radioButtons[title]
        return radio.exists ? radio : window.buttons[title]
    }

    @MainActor private func palette(_ title: String, excluding: String? = nil) -> XCUIElement {
        var p = NSPredicate(format: "label BEGINSWITH %@", title)
        if let excluding {
            p = NSCompoundPredicate(andPredicateWithSubpredicates: [p, NSPredicate(format: "NOT (label BEGINSWITH %@)", excluding)])
        }
        return window.buttons.matching(p).firstMatch
    }

    /// 拼塊區可捲動、視窗不大：欄位在可見範圍外時先往下捲
    @MainActor private func reveal(_ element: XCUIElement) {
        guard element.waitForExistence(timeout: 5) else { return }
        for _ in 0..<25 {
            let f = element.frame
            // 包住這個元素（橫向）且高度足夠的捲動區：拼塊區
            let areas = window.scrollViews.allElementsBoundByIndex.map(\.frame)
                .filter { $0.minX <= f.minX && $0.maxX >= f.maxX && $0.height > 100 && $0.minY <= f.minY + 400 }
            guard let area = areas.min(by: { $0.height < $1.height }) else { return }
            if f.minY >= area.minY && f.maxY <= area.maxY { return }
            let dy: CGFloat = f.maxY > area.maxY ? -100 : 100  // 拼塊面板與參數區都可能需要捲動
            window.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: area.midX - window.frame.minX, dy: area.midY - window.frame.minY))
                .scroll(byDeltaX: 0, deltaY: dy)
            usleep(250_000)
        }
    }

    @MainActor private func type(_ text: String, into field: XCUIElement) {
        reveal(field)
        field.click()
        field.typeKey("a", modifierFlags: .command)
        field.typeKey(XCUIKeyboardKey.delete.rawValue, modifierFlags: [])
        field.typeText(text)
    }

    @MainActor private func shot(_ name: String) {
        app.activate()
        usleep(300_000)
        let a = XCTAttachment(screenshot: window.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
}
