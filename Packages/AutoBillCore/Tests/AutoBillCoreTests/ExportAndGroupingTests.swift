import XCTest
@testable import AutoBillCore

final class ExportAndGroupingTests: XCTestCase {
    private let shanghai = TimeZone(identifier: "Asia/Shanghai")!

    func testPlainAmountHasNoGrouping() {
        XCTAssertEqual(Money.plain(cents: 123456789), "1234567.89")
    }

    func testCSVExportEscapesAndFormats() {
        let record = TransactionRecord(
            date: Date(timeIntervalSince1970: 0),
            amountCents: 123456,
            direction: .expense,
            counterparty: "=危险公式",
            product: "甲,\"乙\"",
            channel: .wechat,
            source: .manual,
            status: .confirmed,
            categoryID: "expense.food",
            note: "一\r\n二",
            orderNo: "10000000000000000001"
        )
        let csv = CSVExporter.export(
            transactions: [record],
            categories: DefaultCategories.all,
            timeZone: shanghai
        )
        let expected = "\u{FEFF}" + CSVExporter.header.joined(separator: ",") + "\r\n"
            + "1970-01-01 08:00:00,支出,1234.56,餐饮,'=危险公式,\"甲,\"\"乙\"\"\",微信,手动记账,已确认,\"一\r\n二\",10000000000000000001\t\r\n"
        XCTAssertEqual(csv, expected)
    }

    func testGroupsByLocalDayNewestFirst() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = shanghai
        // UTC 15:59 与 16:00 分别是北京时间 23:59 和次日 00:00。
        let beforeMidnight = Date(timeIntervalSince1970: 15 * 3600 + 59 * 60)
        let midnight = Date(timeIntervalSince1970: 16 * 3600)
        let later = midnight.addingTimeInterval(60)

        let groups = DayGrouping.group([later, midnight, beforeMidnight], calendar: calendar) { $0 }
        XCTAssertEqual(groups.map(\.items), [[later, midnight], [beforeMidnight]])
        XCTAssertEqual(groups.first?.day, midnight)
    }
}
