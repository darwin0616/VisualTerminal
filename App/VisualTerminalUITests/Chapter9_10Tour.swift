// 階段 05：在畫面上用檔案／文字拼塊與終端機分頁做 linuxfun 第 9、10 章的代表性練習並截圖
// （測試 SSH 伺服器 127.0.0.1:2222，tester / tester；最後刪除建立的檔案）
import XCTest

final class Chapter9_10Tour: XCTestCase {
    var app: XCUIApplication!
    var window: XCUIElement!

    @MainActor
    func testChapter9_10Tour() throws {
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
        shot("24-第9、10章：工作區（6 類拼塊與終端機分頁）")

        // 第 9 章第 2 題：file /bin/cat /etc/passwd /usr/bin/passwd
        reset()
        palette("檔案類型").click()
        type("/bin/cat", into: field("檔案路徑，例如 /bin/cat"))
        tap(window.buttons["加入檔案"])
        type("/etc/passwd", into: field("檔案路徑，例如 /bin/cat", index: 1))
        tap(window.buttons["加入檔案"])
        type("/usr/bin/passwd", into: field("檔案路徑，例如 /bin/cat", index: 2))
        runPipeline()
        shot("25-第9章第2題：檔案類型 file ／bin／cat ／etc／passwd ／usr／bin／passwd")

        // 第 10 章第 3 題：多行文字存成 count.txt（寫入要確認）
        reset()
        palette("輸入文字").click()
        let editor = window.textViews.firstMatch
        editor.click()
        editor.typeText("One\nTwo\nThree\nFour\nFive")
        palette("存到檔案").click()
        type("count.txt", into: field("檔案路徑，例如 count.txt、~/backup.txt"))
        window.buttons["執行"].click()
        XCTAssertTrue(app.staticTexts["要修改伺服器上的檔案嗎？"].waitForExistence(timeout: 5), "沒有出現寫入確認")
        shot("26-第10章第3題：輸入多行文字存到 count.txt 前的確認")
        confirm("執行")

        // 第 10 章第 6 題：tac count.txt
        reset()
        palette("讀取檔案").click()
        choose("倒過來（tac）", in: "讀取方式")
        type("count.txt", into: field("檔案路徑，例如 /etc/passwd、~/logs/*.log"))
        runPipeline()
        shot("27-第10章第6題：讀取檔案（倒過來）tac count.txt")

        // 第 10 章第 10 題：分頁 1 寫入 tailing.txt
        reset()
        palette("輸入文字").click()
        window.textViews.firstMatch.click()
        window.textViews.firstMatch.typeText("this is the first line")
        palette("存到檔案").click()
        type("tailing.txt", into: field("檔案路徑，例如 count.txt、~/backup.txt"))
        window.buttons["執行"].click()
        XCTAssertTrue(app.staticTexts["要修改伺服器上的檔案嗎？"].waitForExistence(timeout: 5))
        confirm("執行")

        // ⌘T 開分頁 2：tail -f tailing.txt
        window.typeKey("t", modifierFlags: .command)
        XCTAssertTrue(window.descendants(matching: .any)["tab-終端機 2"].firstMatch.waitForExistence(timeout: 10), "⌘T 沒有新增分頁")
        sleep(1)
        reset()
        palette("讀取檔案").click()
        choose("持續追蹤（tail -f）", in: "讀取方式")
        type("tailing.txt", into: field("檔案路徑，例如 /etc/passwd、~/logs/*.log"))
        window.buttons["執行"].click()
        sleep(3)
        shot("28-第10章第10題：分頁 2 持續追蹤 tail -f tailing.txt")

        // 回分頁 1 附加一行
        window.descendants(matching: .any)["tab-終端機 1"].firstMatch.click()
        sleep(1)
        reset()
        palette("輸入文字").click()
        window.textViews.firstMatch.click()
        window.textViews.firstMatch.typeText("This is another line")
        palette("存到檔案").click()
        type("tailing.txt", into: field("檔案路徑，例如 count.txt、~/backup.txt"))
        tap(segment("附加到最後（>>）"))
        window.buttons["執行"].click()
        XCTAssertTrue(app.staticTexts["要修改伺服器上的檔案嗎？"].waitForExistence(timeout: 5))
        confirm("執行")
        shot("29-第10章第10題：分頁 1 附加一行（分頁 2 仍在執行，綠點）")

        // 回分頁 2：即時顯示新的一行，再停止
        window.descendants(matching: .any)["tab-終端機 2"].firstMatch.click()
        sleep(2)
        shot("30-第10章第10題：分頁 2 即時顯示新增的一行")
        window.buttons["停止"].firstMatch.click()
        sleep(2)
        shot("31-第10章第10題：停止（相當於 Ctrl-C）")
        window.descendants(matching: .any)["tab-終端機 1"].firstMatch.click()
        sleep(1)

        // 清理：rm count.txt tailing.txt（刪除要確認、紅色）
        reset()
        palette("刪除", excluding: "刪除空目錄").click()
        type("count.txt", into: field("要刪除的檔案或目錄"))
        tap(window.buttons["加入"])
        type("tailing.txt", into: field("要刪除的檔案或目錄", index: 1))
        shot("32-清理：刪除拼塊（紅色標籤與警告）")
        window.buttons["執行"].click()
        XCTAssertTrue(app.staticTexts["要永久刪除嗎？"].waitForExistence(timeout: 5), "沒有出現刪除確認")
        shot("33-清理：刪除前的確認")
        confirm("刪除")
        sleep(2)
        window.buttons["disconnectButton"].click()
    }

    /// 管線換成只有「建立目錄」一塊，下一個資料來源會取代它（不留下之前的過濾與存到檔案）
    @MainActor private func tap(_ e: XCUIElement) {
        reveal(e)
        e.click()
    }

    @MainActor private func reset() {
        palette("建立目錄").click()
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

    @MainActor private func choose(_ item: String, in picker: String) {
        let popup = window.popUpButtons.matching(NSPredicate(format: "label == %@ OR title == %@", picker, picker)).firstMatch
        (popup.exists ? popup : window.popUpButtons.firstMatch).click()
        app.menuItems[item].click()
        usleep(300_000)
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
        for _ in 0..<10 {
            let f = element.frame
            // 包住這個元素（橫向）且高度足夠的捲動區：拼塊區
            let areas = window.scrollViews.allElementsBoundByIndex.map(\.frame)
                .filter { $0.minX <= f.minX && $0.maxX >= f.maxX && $0.height > 100 && $0.minY <= f.minY + 400 }
            guard let area = areas.min(by: { $0.height < $1.height }) else { return }
            if f.minY >= area.minY && f.maxY <= area.maxY { return }
            let dy: CGFloat = f.maxY > area.maxY ? -100 : 100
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
