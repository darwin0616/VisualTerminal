// 階段 03：「這台 Mac」→ 本機 zsh 執行拼塊 → 中斷連線；再用 SSH 連線確認工具列（測試 SSH 伺服器 127.0.0.1:2222，tester / tester）
import XCTest

final class LocalMacTour: XCTestCase {
    @MainActor
    func testLocalMacTour() throws {
        let restoreInput = InputSource.useABC()
        defer { restoreInput() }

        let app = XCUIApplication()
        app.launch()
        app.activate()
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 10))
        let local = window.buttons["localMacButton"]
        XCTAssertTrue(local.waitForExistence(timeout: 5), "連線畫面沒有「這台 Mac」")
        sleep(1)
        shot(window, "12-連線畫面多了「這台 Mac」")

        local.click()
        let run = window.buttons["執行"]
        XCTAssertTrue(run.waitForExistence(timeout: 10), "沒有進入工作區")
        XCTAssertTrue(window.staticTexts.matching(NSPredicate(format: "value BEGINSWITH %@", "已連線：這台 Mac")).firstMatch.exists
                      || window.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "已連線：這台 Mac")).firstMatch.exists,
                      "工具列沒有顯示「已連線：這台 Mac」")
        sleep(2)
        shot(window, "13-這台 Mac 的工作區（上方工具列）")

        palette(window, "搜尋").click()
        type("vt", into: window.textFields.element(boundBy: 0))
        sleep(1)
        window.buttons["執行"].click()
        sleep(4)
        shot(window, "14-在本機執行：容器清單→搜尋 vt")

        window.buttons["disconnectButton"].click()
        XCTAssertTrue(window.buttons["localMacButton"].waitForExistence(timeout: 5), "中斷連線後沒有回到連線畫面")
        sleep(1)
        shot(window, "15-中斷連線後回到連線畫面")

        type("127.0.0.1", into: window.textFields.element(boundBy: 0))
        type("2222", into: window.textFields.element(boundBy: 1))
        type("tester", into: window.textFields.element(boundBy: 2))
        type("tester", into: window.secureTextFields.element(boundBy: 0))
        window.buttons["連線"].click()
        if app.buttons["信任並連線"].waitForExistence(timeout: 5) { app.buttons["信任並連線"].click() }
        XCTAssertTrue(window.buttons["disconnectButton"].waitForExistence(timeout: 20), "SSH 沒有進入工作區")
        sleep(2)
        shot(window, "16-SSH 連線的工具列（tester@127.0.0.1）")
        window.buttons["disconnectButton"].click()
    }

    @MainActor private func palette(_ window: XCUIElement, _ title: String) -> XCUIElement {
        window.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    @MainActor private func type(_ text: String, into field: XCUIElement) {
        field.click()
        field.typeKey("a", modifierFlags: .command)
        field.typeKey(XCUIKeyboardKey.delete.rawValue, modifierFlags: [])
        field.typeText(text)
    }

    @MainActor private func shot(_ element: XCUIElement, _ name: String) {
        XCUIApplication().activate()
        usleep(300_000)
        let a = XCTAttachment(screenshot: element.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
}
