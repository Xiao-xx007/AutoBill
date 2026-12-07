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

        // 滚到环形图，点右上方的扇区，应出现明细
        let chart = app.descendants(matching: .any)["categoryChart"].firstMatch
        for _ in 0..<5 where !(chart.exists && chart.frame.maxY < app.frame.maxY - 100) {
            app.swipeUp(velocity: .slow)
        }
        chart.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .withOffset(CGVector(dx: 60, dy: -70)).tap()
        capture("stats-5-donut")
        XCUIDevice.shared.appearance = .dark
        Thread.sleep(forTimeInterval: 3)
        capture("stats-5-donut-dark")
        XCUIDevice.shared.appearance = .light
        // 示例数据里这个位置是「交通」，圆环中间会显示它的名称
        XCTAssertFalse(app.staticTexts["总支出"].exists, "点扇区应选中一个分类")
        let transport = app.buttons.matching(NSPredicate(format: "selected == true AND label CONTAINS '交通'"))
        XCTAssertTrue(transport.firstMatch.exists)

        app.swipeUp()
        let food = app.buttons.containing(NSPredicate(format: "label CONTAINS '餐饮'")).firstMatch
        XCTAssertTrue(food.waitForExistence(timeout: 5))
        food.tap()
        capture("stats-6-category")
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["餐饮 · 明细"].waitForExistence(timeout: 5))
        capture("stats-7-details")
    }

    func testDeepLinkOpensPendingTransaction() throws {
        app.launch()
        allowNotificationsIfAsked()
        let url = try XCTUnwrap(URL(string: "autobill://pending/00000000-0000-0000-0000-000000000001"))
        XCUIDevice.shared.system.open(url)
        let open = springboard.alerts.buttons.matching(NSPredicate(format: "label IN {'Open', '打开'}")).firstMatch
        if open.waitForExistence(timeout: 5) { open.tap() }
        assertPendingEditorIsOpen()
    }

    func testTappingNotificationWhileRunning() {
        app.launchArguments.append("-sendSampleNotification")
        app.launch()
        allowNotificationsIfAsked()
        tapNotification()
        assertPendingEditorIsOpen()
        capture("notification-editor")
    }

    /// App 已被关闭时点通知：冷启动用的是真实数据库，里面没有示例账目，所以只应停在「待补全」。
    func testTappingNotificationAfterTermination() {
        app.launchArguments.append("-sendSampleNotification")
        app.launch()
        allowNotificationsIfAsked()
        app.terminate()
        tapNotification()
        XCTAssertTrue(app.navigationBars["待补全"].waitForExistence(timeout: 20))
    }

    private var springboard: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.springboard") }

    private func tapNotification() {
        let banner = springboard.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS '云朵便利店'")).firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: 20))
        banner.tap()
    }

    private func assertPendingEditorIsOpen() {
        XCTAssertTrue(app.navigationBars["补全账目"].waitForExistence(timeout: 15))
        XCTAssertEqual(app.textFields["amountField"].value as? String, "12.50")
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
