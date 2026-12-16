// 階段 08：在畫面上用連接拼塊（; && ||）與背景執行（&）做 linuxfun 第 13 章的代表性練習並截圖
// （測試 SSH 伺服器 127.0.0.1:2222，tester / tester；最後刪除 ~/test42，停止背景的 sleep）
import XCTest

final class Chapter13Tour: XCTestCase {
    var app: XCUIApplication!
    var window: XCUIElement!

    @MainActor
    func testChapter13Tour() throws {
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

        // 第 3 題：pwd ; pwd
        reset()
        tap(palette("目前位置"))
        tap(palette("然後"))
        tap(palette("目前位置"))
        runPipeline()
        shot("50-第13章第3題：然後（;）pwd ; pwd")

        // 第 4 題：cd /etc && ls，之後的位置是 /etc
        reset()
        cd("/etc", index: 0)
        tap(palette("成功才"))
        tap(palette("列出目錄"))
        runPipeline()
        waitCwd("/etc")
        shot("51-第13章第4題：成功才（&&）cd ／etc && ls，目前位置變成 ／etc")

        // 第 6 題：cd ; touch test42 && echo it worked || echo it failed
        reset()
        tap(palette("切換目錄"))
        tap(segment("家目錄"))
        touchLine()
        shot("52-第13章第6題：一行五段的拼塊與寫入確認前")
        window.buttons["執行"].click()
        XCTAssertTrue(app.staticTexts["要修改伺服器上的檔案嗎？"].waitForExistence(timeout: 5), "整行有寫入，應該先確認")
        shot("53-第13章第6題：整行的寫入確認")
        confirm("執行")
        waitCwd("~")
        shot("54-第13章第6題：家目錄 → it worked")

        reset()
        cd("/bin", index: 0)
        touchLine()
        window.buttons["執行"].click()
        XCTAssertTrue(app.staticTexts["要修改伺服器上的檔案嗎？"].waitForExistence(timeout: 5))
        confirm("執行")
        waitCwd("/bin")
        shot("55-第13章第6題：／bin → Permission denied、it failed")

        // 第 8 題：sleep 200 &，接著馬上執行 pwd
        reset()
        tap(palette("等待"))
        let seconds = window.textFields["secondsField"]
        reveal(seconds)
        seconds.doubleClick()
        seconds.typeKey("a", modifierFlags: .command)
        seconds.typeText("200")
        tap(palette("背景執行"))
        runPipeline(wait: 1)
        XCTAssertTrue(window.buttons["執行"].firstMatch.isEnabled, "背景執行後應該馬上可以再執行")
        XCTAssertTrue(window.staticTexts["背景執行中…"].exists, "紀錄應該顯示背景執行中")
        shot("56-第13章第8題：背景執行 sleep 200 &")
        reset()
        tap(palette("目前位置"))
        runPipeline()
        shot("57-第13章第8題：背景執行中照常執行 pwd")
        window.buttons["停止"].firstMatch.click()
        sleep(1)
        XCTAssertFalse(window.staticTexts["背景執行中…"].exists, "停止後不應該還在背景執行")
        shot("58-第13章第8題：停止背景的指令")

        // 清理（也是第 9 題的寫法）：cd && rm test42 && echo success || echo failed
        reset()
        tap(palette("切換目錄"))
        tap(segment("家目錄"))
        tap(palette("成功才"))
        tap(palette("刪除", excluding: "刪除空目錄"))
        type("test42", into: field("要刪除的檔案或目錄"))
        tap(palette("成功才"))
        addText("success", index: 0)
        tap(palette("失敗才"))
        addText("failed", index: 1)
        window.buttons["執行"].click()
        XCTAssertTrue(app.staticTexts["要永久刪除嗎？"].waitForExistence(timeout: 5), "整行有刪除，應該出現刪除確認")
        confirm("刪除")
        shot("59-第13章第9題：刪除成功顯示 success")
        window.buttons["disconnectButton"].click()
    }

    @MainActor private func cd(_ path: String, index: Int) {
        tap(palette("切換目錄"))
        tap(segment("指定路徑"))
        type(path, into: field("路徑，例如 /etc、~/dir1、..", index: index))
    }

    /// 接在切換目錄後面：; touch test42 && echo 'it worked' || echo 'it failed'
    @MainActor private func touchLine() {
        tap(palette("然後"))
        tap(palette("建立空檔"))
        type("test42", into: field("檔名，例如 today.txt"))
        tap(palette("成功才"))
        addText("it worked", index: 0)
        tap(palette("失敗才"))
        addText("it failed", index: 1)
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
