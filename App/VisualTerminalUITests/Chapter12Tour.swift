// 階段 07：在畫面上用 Shell 設定拼塊與執行中的輸入欄做 linuxfun 第 12 章的代表性練習並截圖
// （測試 SSH 伺服器 127.0.0.1:2222，tester / tester；最後刪除 ~/testfile、取消別名與 set -x）
import XCTest

final class Chapter12Tour: XCTestCase {
    var app: XCUIApplication!
    var window: XCUIElement!

    @MainActor
    func testChapter12Tour() throws {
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

        // 第 1 題：拆解參數
        tap(palette("拆解參數"))
        type("/etc/cron/cron.allow 'file 42.txt' \"file 33.txt\"", into: window.textFields["argumentsField"])
        runPipeline()
        shot("42-第12章第1題：拆解參數（每個參數一行 [ ]）")

        // 第 13 題：type -a echo
        reset()
        tap(palette("指令類型"))
        tap(segment("全部同名的指令（type -a）"))
        type("echo", into: field("指令名稱，例如 tac、echo、passwd"))
        runPipeline()
        shot("43-第12章第13題：指令類型 type -a echo")

        // 第 7 題：alias city='echo Antwerp'
        tap(palette("別名"))
        tap(segment("建立"))
        type("city", into: window.textFields["aliasNameField"])
        type("echo Antwerp", into: window.textFields["aliasValueField"])
        runPipeline()
        shot("44-第12章第7題：建立別名 city")

        // 第 8、9 題：set -x 之後執行 city
        tap(palette("顯示展開"))
        tap(segment("開啟（set -x）"))
        runPipeline()
        tap(palette("別名"))
        tap(segment("執行"))
        choose("city", in: "別名")
        runPipeline()
        shot("45-第12章第9題：set -x 開啟後執行別名 city（+ echo Antwerp）")

        // 第 10 題：set +x
        tap(palette("顯示展開"))
        tap(segment("關閉（set +x）"))
        runPipeline()

        // 第 16 題：echo -e
        reset()
        tap(palette("輸入文字"))
        window.textViews.firstMatch.click()
        window.textViews.firstMatch.typeText("4+4\\t=8\\n10+14\\t=24")
        tap(window.checkBoxes.matching(NSPredicate(format: "label BEGINSWITH '解讀'")).firstMatch)
        runPipeline()
        shot("46-第12章第16題：輸入文字 echo -e（\\t、\\n）")

        // 第 4 題：touch testfile → rm -i testfile，在輸入欄回答 y
        reset()
        tap(palette("建立空檔"))
        type("testfile", into: field("檔名，例如 today.txt"))
        window.buttons["執行"].click()
        XCTAssertTrue(app.staticTexts["要修改伺服器上的檔案嗎？"].waitForExistence(timeout: 5))
        confirm("執行")
        tap(palette("刪除", excluding: "刪除空目錄"))
        type("testfile", into: field("要刪除的檔案或目錄"))
        tap(window.checkBoxes.matching(NSPredicate(format: "label BEGINSWITH '逐一詢問'")).firstMatch)
        window.buttons["執行"].click()
        XCTAssertTrue(app.staticTexts["要永久刪除嗎？"].waitForExistence(timeout: 5), "沒有出現刪除確認")
        confirm("刪除")
        let input = window.textFields["inputField"]
        XCTAssertTrue(input.waitForExistence(timeout: 10), "rm -i 執行中沒有輸入欄")
        sleep(1)
        shot("47-第12章第4題：rm -i 詢問，輸出紀錄下方出現輸入欄")
        input.click()
        input.typeText("y\r")
        sleep(2)
        XCTAssertFalse(input.exists, "回答後輸入欄應該消失")
        shot("48-第12章第4題：回答 y 之後刪除完成")

        // 第 11 題：unalias city，再執行 city（command not found）
        tap(palette("別名"))
        tap(segment("移除"))
        choose("city", in: "別名")
        runPipeline()
        tap(palette("別名"))
        tap(segment("列出全部"))
        runPipeline()
        shot("49-第12章第11題：移除別名 city 之後列出全部（只剩空的）")
        window.buttons["disconnectButton"].click()
    }

    /// 管線換成只有「建立目錄」一塊，下一個資料來源會取代它（不留下之前的過濾與存到檔案）
    @MainActor private func tap(_ e: XCUIElement) {
        reveal(e)
        e.click()
    }

    @MainActor private func reset() {
        tap(palette("建立目錄"))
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
