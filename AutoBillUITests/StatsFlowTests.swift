import XCTest

/// 用编造的示例数据检查统计页、布局和 deep link。iPhone 与 iPad 都会运行。
final class StatsFlowTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
        app.launchArguments = ["-useSampleData"]
    }

    func testStatistics() {
        app.launch()
        allowNotificationsIfAsked()
        openSection("统计")
        let title = app.staticTexts["periodTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        capture("stats-1-month")

        let month = title.label
        app.buttons["上一个周期"].tap()
        XCTAssertNotEqual(title.label, month)
        app.buttons["今天"].tap()
        XCTAssertEqual(title.label, month)

        app.buttons["两者"].tap()
        for (name, file) in [("日", "stats-2-day"), ("周", "stats-3-week"), ("年", "stats-4-year")] {
            app.buttons[name].firstMatch.tap()
            capture(file)
        }

        app.swipeUp()
        let food = app.buttons.containing(NSPredicate(format: "label CONTAINS '餐饮'")).firstMatch
        XCTAssertTrue(food.waitForExistence(timeout: 5))
        food.tap()
        capture("stats-5-category")
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["餐饮 · 明细"].waitForExistence(timeout: 5))
        capture("stats-6-details")
    }

    func testDeepLinkOpensPendingTransaction() throws {
        app.launch()
        allowNotificationsIfAsked()
        app.open(try XCTUnwrap(URL(string: "autobill://pending/00000000-0000-0000-0000-000000000001")))
        XCTAssertTrue(app.navigationBars["补全账目"].waitForExistence(timeout: 15))
        XCTAssertEqual(app.textFields["amountField"].value as? String, "12.50")
        capture("deeplink")
    }

    private func openSection(_ name: String) {
        if app.tabBars.buttons[name].exists {
            app.tabBars.buttons[name].tap()
        } else {
            app.staticTexts[name].firstMatch.tap()
        }
    }
}

extension XCTestCase {
    func allowNotificationsIfAsked() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.alerts.buttons.matching(NSPredicate(format: "label IN {'Allow', '允许'}")).firstMatch
        if allow.waitForExistence(timeout: 5) { allow.tap() }
    }

    func capture(_ name: String) {
        // 等动画结束再截图。
        Thread.sleep(forTimeInterval: 1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
