// 階段 04：在畫面上用拼塊做 linuxfun 第 8 章的代表性練習並截圖（測試 SSH 伺服器 127.0.0.1:2222，tester / tester）
import XCTest

final class Chapter8Tour: XCTestCase {
    var app: XCUIApplication!
    var window: XCUIElement!

    @MainActor
    func testChapter8Tour() throws {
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
        let cwd = window.descendants(matching: .any).matching(identifier: "cwdLabel").firstMatch
        XCTAssertTrue(cwd.waitForExistence(timeout: 20), "工具列沒有目前位置")
        waitCwd("~")
        sleep(1)
        shot("17-第8章：工作區（目錄、說明拼塊與目前位置）")

        // 第 2 題：cd /etc
        palette("切換目錄").click()
        segment("指定路徑").click()
        type("/etc", into: window.textFields.element(boundBy: 0))
        runPipeline()
        waitCwd("/etc")
        shot("18-第2題：切換目錄 ／etc（目前位置跟著改變）")

        // 第 13 題：ls -lh ／boot
        palette("列出目錄").click()
        type("/boot", into: window.textFields.element(boundBy: 0))
        window.checkBoxes["詳細資料（-l）"].click()
        window.checkBoxes["易讀大小（-h）"].click()
        runPipeline()
        shot("19-第13題：列出目錄 ls -lh ／boot")

        // 第 14 題：mkdir ~/testdir（寫入要確認）
        palette("建立目錄").click()
        type("~/testdir", into: window.textFields.element(boundBy: 0))
        window.buttons["執行"].click()
        let confirm = app.buttons["執行"].firstMatch
        XCTAssertTrue(app.staticTexts["要修改伺服器上的檔案嗎？"].waitForExistence(timeout: 5), "沒有出現寫入確認")
        shot("20-第14題：建立目錄前的確認")
        app.sheets.buttons["執行"].exists ? app.sheets.buttons["執行"].click() : confirm.click()
        sleep(2)

        // 第 18 題：pushd /lib
        palette("目錄堆疊").click()
        type("/lib", into: window.textFields.element(boundBy: 0))
        runPipeline()
        waitCwd("/lib")
        shot("21-第18題：pushd ／lib（堆疊 ／lib ／etc）")

        // 第 18 題：man bash → 搜尋 pushd
        palette("說明文件").click()
        type("bash", into: window.textFields.element(boundBy: 0))
        palette("搜尋").click()
        // 說明文件的卡片較高，搜尋卡片在拼塊區的捲動範圍下方：先捲下去再點欄位
        let searchField = window.textFields.matching(NSPredicate(format: "placeholderValue == %@", "要找的文字")).firstMatch
        window.scrollViews.containing(NSPredicate(format: "placeholderValue == %@", "要找的文字")).firstMatch
            .scroll(byDeltaX: 0, deltaY: -500)
        usleep(300_000)
        searchField.click()
        type("pushd", into: searchField)
        runPipeline(wait: 5)
        shot("22-第18題：說明文件 man bash → 搜尋 pushd")

        // 清理：rmdir ~/testdir
        palette("刪除空目錄").click()
        type("~/testdir", into: window.textFields.element(boundBy: 0))
        window.buttons["執行"].click()
        XCTAssertTrue(app.staticTexts["要修改伺服器上的檔案嗎？"].waitForExistence(timeout: 5))
        app.sheets.buttons["執行"].exists ? app.sheets.buttons["執行"].click() : app.buttons["執行"].firstMatch.click()
        sleep(2)
        shot("23-清理：刪除空目錄 ~／testdir")
        window.buttons["disconnectButton"].click()
    }

    @MainActor private func runPipeline(wait: UInt32 = 2) {
        window.buttons["執行"].click()
        sleep(wait)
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

    @MainActor private func palette(_ title: String) -> XCUIElement {
        window.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    @MainActor private func type(_ text: String, into field: XCUIElement) {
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
