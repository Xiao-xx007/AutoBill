import XCTest
@testable import AutoBillCore

final class StatisticsTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return calendar
    }()

    private var calculator: StatsCalculator { StatsCalculator(calendar: calendar) }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0) -> Date {
        calendar.date(from: DateComponents(
            year: year, month: month, day: day, hour: hour, minute: minute, second: second
        ))!
    }

    private func record(
        _ date: Date, _ cents: Int, _ direction: TransactionDirection = .expense, category: String? = nil
    ) -> TransactionRecord {
        TransactionRecord(
            date: date, amountCents: cents, direction: direction,
            channel: .wechat, source: .manual, status: .confirmed, categoryID: category
        )
    }

    func testDayUsesHoursAndExcludesNextMidnight() {
        let items = [
            record(date(2026, 12, 6, 23, 59, 59), 1),
            record(date(2026, 12, 7, 0, 0, 0), 10),
            record(date(2026, 12, 7, 23, 59, 59), 100),
            record(date(2026, 12, 8, 0, 0, 0), 1000)
        ]
        let report = calculator.report(for: items, period: .day, containing: date(2026, 12, 7, 12))
        XCTAssertEqual(report.buckets.count, 24)
        XCTAssertEqual(report.expenseCents, 110)
        XCTAssertEqual(report.buckets[0].expenseCents, 10)
        XCTAssertEqual(report.buckets[23].expenseCents, 100)
    }

    func testWeekStartsOnMondayAndCrossesYear() {
        // 2026-12-28 是周一，2027-01-03 是周日。
        let items = [
            record(date(2026, 12, 27, 23, 59, 59), 1),
            record(date(2026, 12, 28), 10),
            record(date(2027, 1, 1, 8), 100),
            record(date(2027, 1, 3, 23, 59, 59), 1000),
            record(date(2027, 1, 4), 10000)
        ]
        for day in [date(2026, 12, 28), date(2027, 1, 1), date(2027, 1, 3, 23)] {
            let report = calculator.report(for: items, period: .week, containing: day)
            XCTAssertEqual(report.start, date(2026, 12, 28))
            XCTAssertEqual(report.end, date(2027, 1, 4))
            XCTAssertEqual(report.buckets.map(\.expenseCents), [10, 0, 0, 0, 100, 0, 1000])
        }
        XCTAssertEqual(
            calculator.title(.week, containing: date(2027, 1, 1)),
            "2026年12月28日 – 2027年1月3日"
        )
    }

    func testWeekIgnoresCalendarFirstWeekday() {
        calendar.firstWeekday = 1
        XCTAssertEqual(calculator.periodStart(.week, containing: date(2026, 12, 6)), date(2026, 11, 30))
    }

    func testMonthLengthsAndBoundaries() {
        XCTAssertEqual(calculator.report(for: [], period: .month, containing: date(2028, 2, 10)).buckets.count, 29)
        XCTAssertEqual(calculator.report(for: [], period: .month, containing: date(2026, 2, 10)).buckets.count, 28)

        let items = [
            record(date(2026, 11, 30, 23, 59, 59), 1),
            record(date(2026, 12, 1), 10),
            record(date(2026, 12, 31, 23, 59, 59), 100),
            record(date(2027, 1, 1), 1000)
        ]
        let report = calculator.report(for: items, period: .month, containing: date(2026, 12, 15))
        XCTAssertEqual(report.expenseCents, 110)
        XCTAssertEqual(report.buckets.first?.expenseCents, 10)
        XCTAssertEqual(report.buckets.last?.expenseCents, 100)
    }

    func testYearBoundaries() {
        let items = [
            record(date(2025, 12, 31, 23, 59, 59), 1),
            record(date(2026, 1, 1), 10),
            record(date(2026, 12, 31, 23, 59, 59), 100),
            record(date(2027, 1, 1), 1000)
        ]
        let report = calculator.report(for: items, period: .year, containing: date(2026, 6, 1))
        XCTAssertEqual(report.buckets.count, 12)
        XCTAssertEqual(report.buckets.first?.expenseCents, 10)
        XCTAssertEqual(report.buckets.last?.expenseCents, 100)
        XCTAssertEqual(report.expenseCents, 110)
    }

    func testShiftFromEndOfMonth() {
        XCTAssertEqual(calculator.shift(date(2026, 3, 31), period: .month, by: -1), date(2026, 2, 1))
        XCTAssertEqual(calculator.shift(date(2026, 12, 31), period: .month, by: 1), date(2027, 1, 1))
        XCTAssertEqual(calculator.shift(date(2028, 2, 29), period: .year, by: 1), date(2029, 1, 1))
        XCTAssertEqual(calculator.shift(date(2027, 1, 1), period: .week, by: -1), date(2026, 12, 21))
    }

    func testTimeZoneDecidesTheDay() {
        // 北京时间 12 月 8 日 00:30，在 UTC 仍是 12 月 7 日。
        let items = [record(date(2026, 12, 8, 0, 30), 500)]
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let moment = date(2026, 12, 7, 12)
        XCTAssertEqual(calculator.report(for: items, period: .day, containing: moment).expenseCents, 0)
        XCTAssertEqual(
            StatsCalculator(calendar: utc).report(for: items, period: .day, containing: moment).expenseCents, 500
        )
    }

    func testTotalsAndCategories() {
        let day = date(2026, 12, 7, 9)
        let items = [
            record(day, 300, category: "expense.food"),
            record(day, 200, category: "expense.food"),
            record(day, 900, category: "expense.housing"),
            record(day, 50),
            record(day, 1000, .income, category: "income.salary")
        ]
        let report = calculator.report(for: items, period: .day, containing: day)
        XCTAssertEqual(report.expenseCategories, [
            CategoryTotal(categoryID: "expense.housing", cents: 900, count: 1),
            CategoryTotal(categoryID: "expense.food", cents: 500, count: 2),
            CategoryTotal(categoryID: nil, cents: 50, count: 1)
        ])
        XCTAssertEqual(report.incomeCents, 1000)
        XCTAssertEqual(report.expenseCents, 1450)
        XCTAssertEqual(report.balanceCents, -450)
    }
}
