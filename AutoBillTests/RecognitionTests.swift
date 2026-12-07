import AutoBillCore
import SwiftData
import UIKit
import XCTest
@testable import AutoBill

/// 画出编造的支付页，走一遍「图片 → 文字识别 → 入账」。
@MainActor
final class RecognitionTests: XCTestCase {
    private let size = CGSize(width: 1179, height: 2556)

    private func draw(_ text: String, x: CGFloat? = nil, y: CGFloat, fontSize: CGFloat) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: fontSize, weight: .medium), .foregroundColor: UIColor.black
        ]
        let width = (text as NSString).size(withAttributes: attributes).width
        (text as NSString).draw(at: CGPoint(x: x ?? (size.width - width) / 2, y: y), withAttributes: attributes)
    }

    private func image(_ drawing: () -> Void) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).pngData { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            drawing()
        }
    }

    private func record(_ data: Data, into context: ModelContext) async throws -> BillRecorder.Outcome {
        let lines = try await TextRecognizer.recognize(data)
        print("OCR:", lines.map(\.text))
        return try BillRecorder.save(lines: lines, now: Date(), into: context)
    }

    func testSuccessPageIsRecordedOnce() async throws {
        let container = try AppDatabase.open(inMemory: true)
        let data = image {
            draw("16:54", x: 120, y: 60, fontSize: 48)
            draw("支付成功", y: 420, fontSize: 54)
            draw("云朵便利店", y: 640, fontSize: 50)
            draw("¥12.50", y: 740, fontSize: 130)
            draw("完成", y: 2200, fontSize: 52)
        }
        guard case .recorded(let record) = try await record(data, into: container.mainContext) else {
            return XCTFail("应识别为账单")
        }
        XCTAssertEqual(record.amountCents, 1250)
        XCTAssertEqual(record.direction, .expense)
        XCTAssertEqual(record.counterparty, "云朵便利店")
        XCTAssertEqual(record.status, .pending)
        XCTAssertNil(record.rawText, "默认不保存识别原文")

        let second = try await self.record(data, into: container.mainContext)
        XCTAssertEqual(second, .duplicate(try XCTUnwrap(container.mainContext.fetch(FetchDescriptor<BillTransaction>()).first).record))
    }

    func testDetailPage() async throws {
        let container = try AppDatabase.open(inMemory: true)
        let rows = [
            ("当前状态", "支付成功"), ("支付时间", "2026年12月2日 16:54:03"), ("商品", "虚构商品"),
            ("支付方式", "零钱"), ("交易单号", "4200009999202612020000000001")
        ]
        let data = image {
            draw("星星面馆", y: 420, fontSize: 50)
            draw("-1,234.56", y: 520, fontSize: 120)
            for (index, row) in rows.enumerated() {
                draw(row.0, x: 60, y: 840 + CGFloat(index) * 100, fontSize: 44)
                draw(row.1, x: 340, y: 840 + CGFloat(index) * 100, fontSize: 44)
            }
        }
        guard case .recorded(let record) = try await record(data, into: container.mainContext) else {
            return XCTFail("应识别为账单")
        }
        XCTAssertEqual(record.amountCents, 123456)
        XCTAssertEqual(record.direction, .expense)
        XCTAssertEqual(record.counterparty, "星星面馆")
        XCTAssertEqual(record.orderNo, "4200009999202612020000000001")
        let expected = DateComponents(year: 2026, month: 12, day: 2, hour: 16, minute: 54, second: 3)
        XCTAssertEqual(record.date, Calendar.billing.date(from: expected))
    }

    func testOrdinaryPageIsIgnored() async throws {
        let container = try AppDatabase.open(inMemory: true)
        let data = image {
            draw("云朵毛衣", y: 600, fontSize: 60)
            draw("¥199.00", y: 760, fontSize: 90)
            draw("加入购物车", y: 2200, fontSize: 52)
        }
        let outcome = try await record(data, into: container.mainContext)
        XCTAssertEqual(outcome, .notBill)
        XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<BillTransaction>()), 0)
    }

    func testDeepLinks() throws {
        let id = UUID()
        XCTAssertEqual(DeepLink.transactionID(from: try XCTUnwrap(DeepLink.pendingURL(id: id))), id)
        XCTAssertNil(DeepLink.transactionID(from: try XCTUnwrap(URL(string: "autobill://pending/abc"))))
        XCTAssertNil(DeepLink.transactionID(from: try XCTUnwrap(URL(string: "autobill://other/\(id)"))))
    }
}
