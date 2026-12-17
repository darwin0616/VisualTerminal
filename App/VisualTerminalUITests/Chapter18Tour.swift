// 階段 13：在畫面上用保護檔案、錯誤訊息、存到檔案做 linuxfun 第 18 章的代表性練習並截圖
// （測試 SSH 伺服器 127.0.0.1:2222，tester / tester；只建立 ~/etc.txt 與 ~/tennis.txt，結束時刪除）
import XCTest

final class Chapter18Tour: XCTestCase {
    var app: XCUIApplication!
    var window: XCUIElement!

    @MainActor
    func testChapter18Tour() throws {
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

        // 第 1、2 題：開啟 noclobber，存兩次
        reset()
        tap(palette("保護檔案"))
        expectPreview("set -o noclobber")
        runPipeline()
        for _ in 0..<2 {
            reset()
            list("/etc")
            tap(palette("存到檔案"))
            type("etc.txt", into: field("檔案路徑，例如 count.txt、~/backup.txt"))
            expectPreview("ls /etc > etc.txt")
            runPipeline(wait: 1)
            confirm("執行")
        }
        shot("87-第18章第2題：noclobber 開啟時，第二次不會覆蓋")

        // 第 3、4 題：$- 裡的 C，關閉後消失
        options()
        reset()
        tap(palette("保護檔案"))
        tap(segment("關閉（set +o noclobber）"))
        expectPreview("set +o noclobber")
        runPipeline()
        options()
        shot("88-第18章第3、4題：$- 裡的 C 代表 noclobber，關閉後消失")

        // 錯誤訊息：併入輸出，後面的過濾才看得到
        reset()
        list("/nosuch")
        tap(palette("錯誤訊息"))
        shot("89-第18章：錯誤訊息拼塊（丟掉、存到檔案、併入輸出）")
        tap(segment("併入輸出（2>&1）"))
        tap(palette("計算行數"))
        expectPreview("ls /nosuch 2>&1 | wc -l")
        runPipeline()
        shot("90-第18章：2>&1 之後，計算行數看得到錯誤訊息")

        // 第 6 題：here document
        reset()
        addText("Justine Henin\nVenus Williams\nSerena Williams\nMartina Hingis\nKim Clijsters", index: 0)
        tap(palette("存到檔案"))
        type("tennis.txt", into: field("檔案路徑，例如 count.txt、~/backup.txt"))
        runPipeline(wait: 1)
        confirm("執行")
        reset()
        tap(palette("讀取檔案"))
        type("tennis.txt", into: field("檔案路徑，例如 /etc/passwd、~/logs/*.log"))
        expectPreview("cat tennis.txt")
        runPipeline()
        shot("91-第18章第6題：用 here document 建立人名清單")

        // 清理練習檔
        reset()
        tap(palette("刪除", excluding: "刪除空目錄"))
        type("etc.txt", into: field("要刪除的檔案或目錄"))
        tap(window.buttons["加入"])
        type("tennis.txt", into: field("要刪除的檔案或目錄", index: 1))
        expectPreview("rm etc.txt tennis.txt")
        runPipeline(wait: 1)
        confirm("刪除")
        window.buttons["disconnectButton"].click()
    }

    /// 加入「列出目錄」並填入路徑
    @MainActor private func list(_ path: String) {
        tap(palette("列出目錄"))
        type(path, into: field("路徑（留空＝目前位置）"))
    }

    /// echo "$-"
    @MainActor private func options() {
        reset()
        addText("$-", index: 0)
        toggle("代入變數")
        expectPreview("echo \"$-\"")
        runPipeline()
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
