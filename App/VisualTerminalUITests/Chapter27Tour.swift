// 階段 19：在畫面上用「我的帳號」「登入的使用者」的 w、「新增帳號」做 linuxfun 第 27 章的練習並截圖
// （測試 SSH 伺服器 127.0.0.1:2222，tester / tester；不建立任何檔案，新增帳號會因為沒有權限而失敗）
import XCTest

final class Chapter27Tour: XCTestCase {
    var app: XCUIApplication!
    var window: XCUIElement!

    @MainActor
    func testChapter27Tour() throws {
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

        // 第 1 題：whoami
        reset()
        tap(palette("我的帳號"))
        expectPreview("whoami")
        runPipeline()
        shot("119-第27章第1題：我的帳號 whoami")

        // 第 4 題：id
        reset()
        tap(palette("我的帳號"))
        tap(segment("編號與群組（id）"))
        XCTAssertTrue(window.textFields["userNameField"].waitForExistence(timeout: 5), "選 id 後應該有帳號名稱欄位")
        expectPreview("id")
        runPipeline()
        expectOutput("uid=1000(tester)")
        shot("120-第27章第4題：id 顯示 uid、gid 與群組")

        // 第 3 題：⌘T 開分頁 2 執行「終端機裝置」（才算登入），回到分頁 1 執行 w
        window.typeKey("t", modifierFlags: .command)
        XCTAssertTrue(window.descendants(matching: .any)["tab-終端機 2"].firstMatch.waitForExistence(timeout: 10), "⌘T 沒有新增分頁")
        sleep(1)
        reset()
        tap(palette("終端機裝置"))
        window.buttons["執行"].click()
        let ttyText = window.staticTexts.matching(NSPredicate(format: "value CONTAINS '/dev/pts/' OR label CONTAINS '/dev/pts/'")).firstMatch
        XCTAssertTrue(ttyText.waitForExistence(timeout: 10), "分頁 2 沒有顯示終端機裝置")
        window.descendants(matching: .any)["tab-終端機 1"].firstMatch.click()
        sleep(1)
        reset()
        tap(palette("登入的使用者"))
        tap(segment("加上正在執行的指令（w）"))
        expectPreview("w")
        runPipeline()
        expectOutput("WHAT")
        shot("121-第27章第3題：w 列出登入的使用者與正在執行的指令")
        window.descendants(matching: .any)["tab-終端機 2"].firstMatch.click()
        sleep(1)
        window.buttons["停止"].firstMatch.click()
        sleep(2)
        window.descendants(matching: .any)["tab-終端機 1"].firstMatch.click()
        sleep(1)

        // 第 7 題：一般帳號新增帳號會失敗
        reset()
        tap(palette("新增帳號"))
        type("valentina", into: window.textFields["userNameField"])
        expectPreview("/usr/sbin/useradd valentina")
        runPipeline(wait: 1)
        shot("122-第27章第7題：新增帳號執行前先確認")
        confirm("執行")
        expectOutput("Permission denied")
        shot("123-第27章第7題：一般帳號沒有權限新增帳號")
        window.buttons["disconnectButton"].click()
    }

    /// 輸出紀錄裡有這段文字
    @MainActor private func expectOutput(_ text: String) {
        let p = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)
        XCTAssertTrue(window.staticTexts.matching(p).firstMatch.waitForExistence(timeout: 10), "輸出紀錄應該有 \(text)")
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
