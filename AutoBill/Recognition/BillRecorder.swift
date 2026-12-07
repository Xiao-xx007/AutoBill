import AutoBillCore
import Foundation
import SwiftData

/// 截图 → 文字 → 账单 → 存入待补全 → 通知。
@MainActor
enum BillRecorder {
    enum Outcome: Equatable {
        case notBill
        case recorded(TransactionRecord)
        case duplicate(TransactionRecord)
    }

    @discardableResult
    static func record(imageData: Data, into context: ModelContext) async throws -> Outcome {
        let lines = try await TextRecognizer.recognize(imageData)
        let outcome = try save(lines: lines, now: Date(), into: context)
        switch outcome {
        case .notBill:
            break
        case .recorded(let record):
            await NotificationManager.shared.notify(about: record, isDuplicate: false)
        case .duplicate(let record):
            await NotificationManager.shared.notify(about: record, isDuplicate: true)
        }
        return outcome
    }

    static func save(lines: [OCRLine], now: Date, into context: ModelContext) throws -> Outcome {
        let input = BillInput(lines: lines, now: now, calendar: .billing)
        guard let bill = BillParser().parse(input) else { return .notBill }

        let savesRawText = UserDefaults.standard.bool(forKey: SettingsKeys.savesRawText)
        let record = TransactionRecord(
            date: bill.date ?? now,
            amountCents: bill.amountCents,
            direction: bill.direction,
            counterparty: bill.counterparty,
            product: bill.product,
            channel: bill.channel,
            source: .screenshot,
            status: .pending,
            orderNo: bill.orderNo,
            rawText: savesRawText ? lines.map(\.text).joined(separator: "\n") : nil,
            createdAt: now
        )

        let cents = record.amountCents
        let sameAmount = try context.fetch(
            FetchDescriptor<BillTransaction>(predicate: #Predicate { $0.amountCents == cents })
        )
        if let existing = sameAmount.map(\.record).first(where: {
            ScreenshotDuplicate.matches(existing: $0, new: record)
        }) {
            return .duplicate(existing)
        }

        context.insert(BillTransaction(record: record))
        try context.saveOrRollback()
        return .recorded(record)
    }
}

extension Calendar {
    /// 固定用公历，避免系统设成其他历法时年份出错；时区跟随系统。
    static var billing: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }
}
