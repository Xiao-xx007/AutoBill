import XCTest
@testable import AutoBillCore

/// 所有商户、单号、金额都是编造的。
final class BillParserTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return calendar
    }()

    private var now: Date { date(2026, 12, 7, 12, 0, 0) }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int, _ s: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min, second: s))!
    }

    // MARK: - 版面辅助

    private enum Item {
        case center(String)
        case big(String)
        case pair(String, String)
    }

    /// 按从上到下的顺序生成带坐标的文本行。
    private func page(_ items: [Item]) -> [OCRLine] {
        var lines = [OCRLine(text: "16:54", x: 0.1, y: 0.02, width: 0.1, height: 0.015)]
        var y = 0.1
        for item in items {
            switch item {
            case .center(let text):
                lines.append(OCRLine(text: text, x: 0.35, y: y, width: 0.3, height: 0.018))
                y += 0.04
            case .big(let text):
                lines.append(OCRLine(text: text, x: 0.3, y: y, width: 0.4, height: 0.045))
                y += 0.07
            case .pair(let label, let value):
                lines.append(OCRLine(text: label, x: 0.05, y: y, width: 0.2, height: 0.016))
                lines.append(OCRLine(text: value, x: 0.35, y: y + 0.001, width: 0.5, height: 0.016))
                y += 0.04
            }
        }
        // 打乱顺序，确认解析只依赖坐标。
        return lines.reversed()
    }

    private func parse(_ items: [Item]) -> ParsedBill? {
        BillParser().parse(BillInput(lines: page(items), now: now, calendar: calendar))
    }

    private func parseText(_ text: String) -> ParsedBill? {
        BillParser().parse(BillInput(text: text, now: now, calendar: calendar))
    }

    // MARK: - 微信

    func testWeChatSuccessPage() {
        let bill = parse([.center("支付成功"), .center("云朵便利店"), .big("¥12.50"), .center("完成")])
        XCTAssertEqual(bill?.amountCents, 1250)
        XCTAssertEqual(bill?.direction, .expense)
        XCTAssertEqual(bill?.counterparty, "云朵便利店")
        XCTAssertEqual(bill?.channel, .wechat)
        XCTAssertEqual(bill?.layout, .wechatSuccess)
        XCTAssertNil(bill?.date)
        XCTAssertNil(bill?.orderNo)
    }

    func testWeChatSuccessPageWithDiscountUsesPaidAmount() {
        let bill = parse([
            .center("支付成功"), .center("云朵便利店"), .big("¥ 9.90"), .center("¥12.90"),
            .pair("优惠", "-¥3.00"), .pair("支付方式", "零钱"), .center("完成")
        ])
        XCTAssertEqual(bill?.amountCents, 990)
        XCTAssertEqual(bill?.direction, .expense)
        XCTAssertEqual(bill?.paymentMethod, "零钱")
    }

    func testWeChatTransferPages() {
        let paid = parse([.center("支付成功"), .center("待阿树确认收款"), .big("¥100.00"), .center("完成")])
        XCTAssertEqual(paid?.direction, .expense)
        XCTAssertEqual(paid?.counterparty, "阿树")

        let accepted = parse([.center("阿树已收款"), .big("¥100.00"), .pair("转账时间", "2026年12月2日 16:54:03")])
        XCTAssertEqual(accepted?.direction, .expense)
        XCTAssertEqual(accepted?.counterparty, "阿树")

        let received = parse([
            .center("你已收款"), .big("¥100.00"),
            .pair("转账时间", "2026年12月2日 16:54:03"), .pair("收款时间", "2026年12月2日 17:00:00")
        ])
        XCTAssertEqual(received?.direction, .income)
        XCTAssertEqual(received?.date, date(2026, 12, 2, 17, 0, 0))
    }

    func testWeChatDetailPage() {
        let bill = parse([
            .center("全部账单"), .center("云朵便利店"), .big("-1,234.56"),
            .pair("当前状态", "支付成功"),
            .pair("支付时间", "2026年12月2日 16:54:03"),
            .pair("商品", "虚构商品 一份"),
            .pair("商户全称", "云朵便利店有限公司"),
            .pair("支付方式", "零钱"),
            .pair("交易单号", "4200009999202612020000000001"),
            .pair("商户单号", "TEST20261202000001")
        ])
        XCTAssertEqual(bill?.amountCents, 123456)
        XCTAssertEqual(bill?.direction, .expense)
        XCTAssertEqual(bill?.counterparty, "云朵便利店")
        XCTAssertEqual(bill?.product, "虚构商品 一份")
        XCTAssertEqual(bill?.date, date(2026, 12, 2, 16, 54, 3))
        XCTAssertEqual(bill?.paymentMethod, "零钱")
        XCTAssertEqual(bill?.orderNo, "4200009999202612020000000001")
        XCTAssertEqual(bill?.layout, .wechatDetail)
    }

    func testWeChatIncomeDetailPage() {
        let bill = parse([
            .center("微信红包-来自阿树"), .big("+5.00"),
            .pair("当前状态", "已存入零钱"),
            .pair("收款时间", "2026年12月2日 16:54:03"),
            .pair("交易单号", "1000099999202612020000000001")
        ])
        XCTAssertEqual(bill?.amountCents, 500)
        XCTAssertEqual(bill?.direction, .income)
        XCTAssertEqual(bill?.counterparty, "阿树")
        XCTAssertEqual(bill?.channel, .wechat)
    }

    // MARK: - 支付宝

    func testAlipaySuccessPage() {
        let bill = parse([
            .center("支付成功"), .big("¥23.00"),
            .pair("收款方", "星星面馆"), .pair("付款方式", "花呗"), .center("完成")
        ])
        XCTAssertEqual(bill?.amountCents, 2300)
        XCTAssertEqual(bill?.direction, .expense)
        XCTAssertEqual(bill?.counterparty, "星星面馆")
        XCTAssertEqual(bill?.channel, .alipay)
        XCTAssertEqual(bill?.layout, .alipaySuccess)
        XCTAssertEqual(bill?.paymentMethod, "花呗")
    }

    func testAlipaySuccessPageWithNameBelowAmount() {
        let bill = parse([.center("付款成功"), .big("23.00"), .center("星星面馆"), .center("余额宝"), .center("完成")])
        XCTAssertEqual(bill?.counterparty, "星星面馆")
        XCTAssertEqual(bill?.channel, .alipay)
    }

    func testAlipayDetailPage() {
        let bill = parse([
            .center("账单详情"), .center("星星面馆 >"), .big("-23.00"), .center("交易成功"),
            .pair("创建时间", "2026-12-02 16:53:50"),
            .pair("付款时间", "2026-12-02 16:54:03"),
            .pair("付款方式", "余额宝"),
            .pair("商品说明", "虚构套餐"),
            .pair("订单号", "2026120222000000000000000001"),
            .pair("商家订单号", "TEST0000000001")
        ])
        XCTAssertEqual(bill?.amountCents, 2300)
        XCTAssertEqual(bill?.counterparty, "星星面馆")
        XCTAssertEqual(bill?.product, "虚构套餐")
        XCTAssertEqual(bill?.date, date(2026, 12, 2, 16, 54, 3))
        XCTAssertEqual(bill?.orderNo, "2026120222000000000000000001")
        XCTAssertEqual(bill?.layout, .alipayDetail)
    }

    func testAlipayRefundIsIncome() {
        let bill = parse([.center("账单详情"), .center("星星面馆"), .big("23.00"), .center("退款成功"), .pair("创建时间", "2026-12-02 16:53:50")])
        XCTAssertEqual(bill?.direction, .income)
        XCTAssertEqual(bill?.channel, .alipay)
    }

    // MARK: - 金额与文字误差

    func testAmountVariants() {
        let cases: [(String, Int)] = [
            ("¥0.01", 1), ("￥12.5", 1250), ("¥ 88", 8800), ("Y12.50", 1250), ("12.50元", 1250),
            ("¥1，234.00", 123400), ("¥１２.５０", 1250), ("¥1,000,000.00", 100000000)
        ]
        for (text, cents) in cases {
            XCTAssertEqual(parse([.center("支付成功"), .center("小店"), .big(text)])?.amountCents, cents, text)
        }
        XCTAssertEqual(parse([.center("小店"), .big("一12.50"), .pair("当前状态", "支付成功")])?.amountCents, 1250)
    }

    func testAmountSplitFromCurrencySymbol() {
        var lines = page([.center("支付成功"), .center("小店")])
        lines.append(OCRLine(text: "¥", x: 0.3, y: 0.205, width: 0.03, height: 0.03))
        lines.append(OCRLine(text: "88", x: 0.35, y: 0.2, width: 0.2, height: 0.045))
        let bill = BillParser().parse(BillInput(lines: lines, now: now, calendar: calendar))
        XCTAssertEqual(bill?.amountCents, 8800)
        XCTAssertEqual(bill?.counterparty, "小店")
    }

    func testPaidLabelWinsWhenSizesAreEqual() {
        let bill = parseText("支付成功\n订单金额 ¥15.00\n¥15.00\n实付 ¥12.00")
        XCTAssertEqual(bill?.amountCents, 1200)
    }

    func testWrappedOrderNumberIsJoined() {
        let bill = parse([
            .center("小店"), .big("-1.00"), .pair("当前状态", "支付成功"),
            .pair("交易单号", "42000099992026120200"), .center("00000001"), .pair("商户单号", "TEST1")
        ])
        XCTAssertEqual(bill?.orderNo, "4200009999202612020000000001")
    }

    func testDateFormats() {
        let expected = date(2026, 12, 2, 16, 54, 3)
        for text in ["2026年12月2日 16:54:03", "2026年12月2日16:54:03", "2026-12-02 16:54:03", "2026/12/2 16：54：03"] {
            XCTAssertEqual(BillDateParser.parse(text, now: now, calendar: calendar), expected, text)
        }
        XCTAssertEqual(BillDateParser.parse("2026-12-02 16:54", now: now, calendar: calendar), date(2026, 12, 2, 16, 54, 0))
        // 没有年份且今年还没到的日期算去年。
        XCTAssertEqual(BillDateParser.parse("12月30日 08:00", now: now, calendar: calendar), date(2025, 12, 30, 8, 0, 0))
        for text in ["2026-02-30 10:00:00", "2026-13-01 10:00:00", "2026-12-02 25:00:00", "2030-01-01 10:00:00", "16:54"] {
            XCTAssertNil(BillDateParser.parse(text, now: now, calendar: calendar), text)
        }
    }

    // MARK: - 非账单

    func testRejectsNonBills() {
        XCTAssertNil(parse([]))
        XCTAssertNil(parse([.center("支付成功"), .center("云朵便利店"), .center("完成")]), "没有金额")
        XCTAssertNil(parse([.center("云朵毛衣"), .big("¥199.00"), .center("加入购物车"), .center("立即购买")]), "商品页")
        XCTAssertNil(parse([.center("云朵便利店"), .big("¥12.50"), .center("立即支付")]), "付款前")
        XCTAssertNil(parse([.center("支付失败"), .big("¥12.50")]))
        XCTAssertNil(parse([.center("请收款"), .big("¥12.50"), .center("待你收款")]), "还没收的转账")
        XCTAssertNil(parse([.center("支付成功"), .big("¥0.00")]), "零元")
        XCTAssertNil(parse([.center("支付成功"), .big("85")]), "没有货币符号的整数")
        XCTAssertNil(parse([.center("我昨天在那家店已支付了一笔钱你记得帮我看看到底对不对"), .big("¥12.50")]), "聊天长句")
        XCTAssertNil(parse([.center("零钱转入零钱通"), .big("¥500.00")]), "自己账户间划转")
    }

    // MARK: - 重复截图

    func testScreenshotDuplicates() {
        func record(
            _ seconds: TimeInterval, order: String? = nil, name: String = "小店", source: TransactionSource = .screenshot
        ) -> TransactionRecord {
            TransactionRecord(
                date: now.addingTimeInterval(seconds), amountCents: 100, direction: .expense, counterparty: name,
                channel: .wechat, source: source, status: .pending, orderNo: order
            )
        }
        XCTAssertTrue(ScreenshotDuplicate.matches(existing: record(0), new: record(20)))
        XCTAssertFalse(ScreenshotDuplicate.matches(existing: record(0), new: record(61)))
        XCTAssertFalse(ScreenshotDuplicate.matches(existing: record(0), new: record(0, name: "别家")))
        XCTAssertFalse(ScreenshotDuplicate.matches(existing: record(0, source: .manual), new: record(0)))
        XCTAssertTrue(ScreenshotDuplicate.matches(existing: record(0, order: "A1", source: .csv), new: record(9999, order: "A1")))
        XCTAssertFalse(ScreenshotDuplicate.matches(existing: record(0, order: "A1"), new: record(0, order: "A2")))
    }
}
