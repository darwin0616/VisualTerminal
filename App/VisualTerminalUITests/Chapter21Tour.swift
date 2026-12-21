// 階段 16：在畫面上用正規表示式的搜尋、取代、批次改名、修改檔案內容、重複執行做 linuxfun 第 21 章的代表性練習並截圖
// （測試 SSH 伺服器 127.0.0.1:2222，tester / tester；只建立 ~/today、~/aTXT.TXT，結束時刪除）
import XCTest

final class Chapter21Tour: XCTestCase {
    var app: XCUIApplication!
    var window: XCUIElement!

    @MainActor
    func testChapter21Tour() throws {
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

        // 21.2.5：行尾
        reset()
        addText("Tania\nLaura\nValentina\nFleur\nFloor", index: 0)
        tap(palette("搜尋"))
        type("r$", into: field("要找的文字"))
        toggle("不分大小寫")
        toggle("使用正規表示式")
        tap(segment("基本（BRE）"))
        runPipeline()
        shot("104-第21章：搜尋用正規表示式 r$（行尾）")

        // 21.4.6：分組與引用
        reset()
        addText("2014-04-01", index: 0)
        tap(palette("取代"))
        type("\\(....\\)-\\(..\\)-\\(..\\)", into: window.textFields["sedFindField"])
        type("\\3:\\2:\\1", into: window.textFields["sedReplaceField"])
        toggle("每一行的每一個都換")
        toggle("使用正規表示式")
        tap(segment("基本（BRE）"))
        expectPreview("echo 2014-04-01 | sed 's/\\(....\\)-\\(..\\)-\\(..\\)/\\3:\\2:\\1/'")
        runPipeline()
        shot("105-第21章：取代用分組引用，日期倒過來")

        // 21.3.4：批次改名只預覽
        reset()
        tap(palette("建立空檔"))
        type("aTXT.TXT", into: field("檔名，例如 today.txt"))
        runPipeline(wait: 1)
        confirm("執行")
        reset()
        tap(palette("批次改名"))
        type("TXT", into: field("要找的文字，例如 .conf"))
        type("txt", into: field("換成，例如 .backup"))
        toggle("只換檔名結尾")
        toggle("每一個都換")
        toggle("只預覽")
        type("aTXT.TXT", into: field("要改名的檔案，例如 *.conf"))
        expectPreview("rename -n s/TXT/txt/g aTXT.TXT")
        runPipeline()
        shot("106-第21章：批次改名 g 與只預覽（-n）")

        // 21.4.2：修改檔案內容
        reset()
        addText("Sunday", index: 0)
        tap(palette("存到檔案"))
        type("today", into: field("檔案路徑，例如 count.txt、~/backup.txt"))
        runPipeline(wait: 1)
        confirm("執行")
        reset()
        tap(palette("修改檔案內容"))
        type("today", into: field("要修改的檔案，例如 today、*.conf"))
        type("Sun", into: window.textFields["sedFindField"])
        type("Mon", into: window.textFields["sedReplaceField"])
        expectPreview("sed -i s/Sun/Mon/g today")
        runPipeline(wait: 1)
        shot("107-第21章：修改檔案內容（sed -i）前先確認")
        confirm("執行")

        // 21.5：重複執行時取代
        reset()
        tap(palette("列出目錄"))
        type("today", into: field("路徑（留空＝目前位置）"))
        toggle("詳細資料")
        runPipeline()
        reset()
        tap(palette("重複執行"))
        tap(segment("開頭是（!e）"))
        type("ls", into: window.textFields["repeatTextField"])
        toggle("取代文字")
        type("today", into: window.textFields["substituteOldField"])
        type("aTXT.TXT", into: window.textFields["substituteNewField"])
        expectPreview("!ls:s/today/aTXT.TXT")
        shot("108-第21章：重複執行時取代文字")
        runPipeline()
        shot("109-第21章：取代後執行的指令")

        // 清理練習檔
        reset()
        tap(palette("刪除", excluding: "刪除空目錄"))
        type("today", into: field("要刪除的檔案或目錄"))
        tap(window.buttons["加入"].firstMatch)
        type("aTXT.TXT", into: field("要刪除的檔案或目錄", index: 1))
        expectPreview("rm today aTXT.TXT")
        runPipeline(wait: 1)
        confirm("刪除")
        window.buttons["disconnectButton"].click()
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
