// 階段 06：在畫面上用 dd、od、終端機裝置拼塊做 linuxfun 第 11 章的代表性練習並截圖
// （測試 SSH 伺服器 127.0.0.1:2222，tester / tester；最後刪除 ~/test）
import XCTest

final class Chapter11Tour: XCTestCase {
    var app: XCUIApplication!
    var window: XCUIElement!

    @MainActor
    func testChapter11Tour() throws {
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

        // 第 3 題：mkdir ~/test → cd ~/test
        tap(palette("建立目錄"))
        type("~/test", into: field("目錄路徑，例如 ~/testdir"))
        window.buttons["執行"].click()
        XCTAssertTrue(app.staticTexts["要修改伺服器上的檔案嗎？"].waitForExistence(timeout: 5))
        confirm("執行")
        tap(palette("切換目錄"))
        tap(segment("指定路徑"))
        type("~/test", into: field("路徑，例如 /etc、~/dir1、.."))
        runPipeline()
        waitCwd("~/test")

        // dd if=/dev/zero of=zeroes.txt count=1 bs=100
        tap(palette("複製位元組"))
        type("/dev/zero", into: field("來源，例如 /dev/zero、/dev/random"))
        type("zeroes.txt", into: field("目的地檔案，例如 zeroes.txt"))
        let bs = window.textFields["blockSizeField"]
        reveal(bs)
        bs.doubleClick()
        bs.typeKey("a", modifierFlags: .command)
        bs.typeText("100")
        usleep(300_000)
        shot("34-第11章第3題：複製位元組（dd）的參數")
        window.buttons["執行"].click()
        XCTAssertTrue(app.staticTexts["要修改伺服器上的檔案嗎？"].waitForExistence(timeout: 5), "dd 沒有出現寫入確認")
        shot("35-第11章第3題：dd 執行前的確認")
        confirm("執行")

        // od zeroes.txt
        reset()
        tap(palette("位元組內容"))
        type("zeroes.txt", into: field("檔案路徑，例如 zeroes.txt"))
        runPipeline()
        shot("36-第11章第3題：位元組內容 od zeroes.txt（全部是 0）")

        // 第 5 題：ls -l /dev/sd* /dev/hd*
        reset()
        tap(palette("列出目錄"))
        type("/dev/sd*", into: field("路徑（留空＝目前位置）"))
        tap(window.buttons["加入路徑"])
        type("/dev/hd*", into: field("路徑（留空＝目前位置）", index: 1))
        tap(window.checkBoxes["詳細資料（-l）"])
        runPipeline()
        shot("37-第11章第5題：ls -l ／dev／sd* ／dev／hd*（b 是 block 裝置）")

        // 第 13 題：⌘T 開分頁 2，執行「終端機裝置」
        window.typeKey("t", modifierFlags: .command)
        XCTAssertTrue(window.descendants(matching: .any)["tab-終端機 2"].firstMatch.waitForExistence(timeout: 10), "⌘T 沒有新增分頁")
        sleep(1)
        reset()
        tap(palette("終端機裝置"))
        window.buttons["執行"].click()
        let ttyText = window.staticTexts.matching(NSPredicate(format: "value CONTAINS '/dev/pts/' OR label CONTAINS '/dev/pts/'")).firstMatch
        XCTAssertTrue(ttyText.waitForExistence(timeout: 10), "分頁 2 沒有顯示終端機裝置")
        sleep(1)
        shot("38-第11章第13題：分頁 2 的終端機裝置（tty、who am i）")
        let shown = ttyText.label + " " + String(describing: ttyText.value ?? "")
        let device = shown.range(of: "/dev/pts/[0-9]+", options: .regularExpression).map { String(shown[$0]) } ?? "/dev/pts/0"

        // 分頁 1：echo Hello > /dev/pts/N
        window.descendants(matching: .any)["tab-終端機 1"].firstMatch.click()
        sleep(1)
        reset()
        tap(palette("輸入文字"))
        window.textViews.firstMatch.click()
        window.textViews.firstMatch.typeText("Hello")
        tap(palette("存到檔案"))
        type(device, into: field("檔案路徑，例如 count.txt、~/backup.txt"))
        window.buttons["執行"].click()
        XCTAssertTrue(app.staticTexts["要修改伺服器上的檔案嗎？"].waitForExistence(timeout: 5))
        confirm("執行")
        shot("39-第11章第13題：分頁 1 把 Hello 送到 \(device.replacingOccurrences(of: "/", with: "／"))")

        window.descendants(matching: .any)["tab-終端機 2"].firstMatch.click()
        sleep(2)
        shot("40-第11章第13題：分頁 2 收到 Hello")
        window.buttons["停止"].firstMatch.click()
        sleep(2)
        window.descendants(matching: .any)["tab-終端機 1"].firstMatch.click()
        sleep(1)

        // 清理：cd ~ → rm -r ~/test
        tap(palette("切換目錄"))
        tap(segment("家目錄"))
        runPipeline()
        waitCwd("~")
        tap(palette("刪除", excluding: "刪除空目錄"))
        type("~/test", into: field("要刪除的檔案或目錄"))
        tap(window.checkBoxes["包含目錄與裡面的所有檔案（-r）"])
        window.buttons["執行"].click()
        XCTAssertTrue(app.staticTexts["要永久刪除嗎？"].waitForExistence(timeout: 5), "沒有出現刪除確認")
        confirm("刪除")
        sleep(2)
        shot("41-第11章：清理（刪除 ~／test）")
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
