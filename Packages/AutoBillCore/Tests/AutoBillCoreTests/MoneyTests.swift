import XCTest
@testable import AutoBillCore

final class MoneyTests: XCTestCase {
    func testParsesValidAmounts() {
        XCTAssertEqual(Money.parseCents("0.01"), 1)
        XCTAssertEqual(Money.parseCents("12"), 1200)
        XCTAssertEqual(Money.parseCents("12.3"), 1230)
        XCTAssertEqual(Money.parseCents("¥1,234.56"), 123456)
        XCTAssertEqual(Money.parseCents("￥ 1，234，567.89"), 123456789)
        XCTAssertEqual(Money.parseCents("-8.80"), -880)
        XCTAssertEqual(Money.parseCents("+8.80"), 880)
    }

    func testRejectsInvalidAmounts() {
        let invalid = ["", "¥", "-", "abc", ".5", "5.", "1.234", "1.2.3", "12,34", ",123", "1234,567", "１２"]
        for text in invalid {
            XCTAssertNil(Money.parseCents(text), "应当拒绝：\(text)")
        }
    }

    func testRejectsOverflow() {
        XCTAssertNil(Money.parseCents("99999999999999999999"))
        XCTAssertNil(Money.parseCents("9223372036854775807"))
    }

    func testFormatsCents() {
        XCTAssertEqual(Money.format(cents: 0), "0.00")
        XCTAssertEqual(Money.format(cents: 5), "0.05")
        XCTAssertEqual(Money.format(cents: 99999), "999.99")
        XCTAssertEqual(Money.format(cents: 100000), "1,000.00")
        XCTAssertEqual(Money.format(cents: -123456789), "-1,234,567.89")
    }

    func testRoundTrip() {
        for cents in [0, 1, 10, 99, 100, 12345, 100000000, -4567] {
            XCTAssertEqual(Money.parseCents(Money.format(cents: cents)), cents)
        }
    }
}
