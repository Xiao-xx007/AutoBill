import XCTest

/// 在模拟器上走一遍主要流程并截图。数据全部是编造的。
final class LedgerFlowTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
    }

    func testAddCompleteAndPersist() {
        app.launch()

        // 记一笔完整的账
        openEditor(amount: "12.50")
        app.buttons["餐饮"].tap()
        let merchant = app.textFields["对方 / 商户"]
        merchant.tap()
        merchant.typeText("Test Cafe")
        app.buttons["收起键盘"].tap()
        capture("1-editor")
        app.navigationBars.buttons["保存"].tap()
        XCTAssertTrue(row(containing: "Test Cafe").waitForExistence(timeout: 5))

        // 只填金额，存到待补全
        openEditor(amount: "8.80")
        app.swipeUp()
        app.buttons["先存着，稍后补全"].tap()
        XCTAssertTrue(row(containing: "8.80").waitForExistence(timeout: 5))
        capture("2-ledger")

        // 在收件箱里补全
        app.tabBars.buttons["待补全"].tap()
        let pendingRow = row(containing: "8.80")
        XCTAssertTrue(pendingRow.waitForExistence(timeout: 5))
        capture("3-inbox")
        pendingRow.tap()
        let confirm = app.navigationBars.buttons["确认入账"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCTAssertFalse(confirm.isEnabled, "没选分类时不能确认")
        app.buttons["交通"].tap()
        confirm.tap()
        XCTAssertTrue(app.staticTexts["没有待补全的账目"].waitForExistence(timeout: 5))

        // 设置页与导出面板
        app.tabBars.buttons["设置"].tap()
        capture("4-settings")
        app.buttons["导出 JSON 备份"].tap()
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 15))
        capture("5-export")

        // 重启后数据还在
        app.terminate()
        app.launch()
        XCTAssertTrue(row(containing: "Test Cafe").waitForExistence(timeout: 10))

        // 左滑删除
        row(containing: "Test Cafe").swipeLeft()
        app.buttons["删除"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["删除这笔账目？"].waitForExistence(timeout: 5))
        capture("6-delete")
        app.sheets.buttons["删除"].firstMatch.tap()
        XCTAssertTrue(row(containing: "Test Cafe").waitForNonExistence(timeout: 5))
    }

    private func openEditor(amount: String) {
        app.navigationBars.buttons["记一笔"].tap()
        let field = app.textFields["amountField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(amount)
        app.buttons["收起键盘"].tap()
    }

    private func row(containing text: String) -> XCUIElement {
        app.buttons.containing(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
