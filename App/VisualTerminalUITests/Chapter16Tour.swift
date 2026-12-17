// 階段 11：在畫面上用「歷史紀錄」「重複執行」「放回拼塊」做 linuxfun 第 16 章的代表性練習並截圖
// （測試 SSH 伺服器 127.0.0.1:2222，tester / tester；只在工作階段裡設定變數，不改動檔案）
import XCTest

final class Chapter16Tour: XCTestCase {
    var app: XCUIApplication!
    var window: XCUIElement!

    @MainActor
    func testChapter16Tour() throws {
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

        // 第 1、2 題：echo … 42，再用 !! 重複
        reset()
        addText("The answer to the meaning of life, the universe and everything is 42", index: 0)
        runPipeline()
        reset()
        tap(palette("重複執行"))
        expectPreview("!!")
        shot("75-第16章第2題：重複執行 !!（預覽會執行的指令）")
        runPipeline()
        reset()
        tap(palette("重複執行"))
        tap(segment("開頭是（!e）"))
        type("e", into: window.textFields["repeatTextField"])
        expectPreview("!e")
        runPipeline()
        shot("76-第16章第2題：!! 與 !e 執行後，拼塊換成當時的")

        // 第 3 題：history 5
        reset()
        tap(palette("歷史紀錄"))
        runPipeline()
        shot("77-第16章第3題：history 的編號與指令")

        // 第 4 題：用編號
        reset()
        tap(palette("重複執行"))
        tap(segment("編號（!5）"))
        type("1", into: window.textFields["repeatNumberField"])
        expectPreview("!1")
        runPipeline()
        shot("78-第16章第4題：用編號重複執行 !1")

        // 第 5、8 題：HISTSIZE
        reset()
        addText("$HISTSIZE", index: 0)
        toggle("代入變數")
        runPipeline()
        reset()
        variable("HISTSIZE", "5000")
        runPipeline()
        reset()
        addText("$HISTSIZE", index: 0)
        toggle("代入變數")
        runPipeline()
        shot("79-第16章第5、8題：HISTSIZE 1000 → 5000")

        // 放回拼塊：最後一筆紀錄的按鈕
        reset()
        let buttons = window.buttons.matching(NSPredicate(format: "label == %@", "放回拼塊"))
        XCTAssertGreaterThanOrEqual(buttons.count, 7, "每一筆紀錄都應該有放回拼塊")
        buttons.element(boundBy: buttons.count - 1).click()
        usleep(500_000)
        expectPreview("echo \"$HISTSIZE\"")
        shot("80-第16章：從輸出紀錄放回拼塊")
        window.buttons["disconnectButton"].click()
    }

    /// 加入「變數」並填入名稱與值；index 是第幾個變數拼塊
    @MainActor private func variable(_ name: String, _ value: String, index: Int = 0) {
        tap(palette("變數", excluding: "變數清單"))
        type(name, into: window.textFields.matching(identifier: "variableNameField").element(boundBy: index))
        type(value, into: window.textFields.matching(identifier: "variableValueField").element(boundBy: index))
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

    @MainActor private func cd(_ path: String, index: Int) {
        tap(palette("切換目錄"))
        tap(segment("指定路徑"))
        type(path, into: field("路徑，例如 /etc、~/dir1、..", index: index))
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
