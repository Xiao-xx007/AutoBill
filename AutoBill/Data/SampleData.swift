#if DEBUG
import AutoBillCore
import Foundation
import SwiftData

/// 仅供模拟器测试：内存数据库加编造的账目。不会编译进 Release 版 ipa。
enum SampleData {
    static let pendingID = "00000000-0000-0000-0000-000000000001"

    static var isRequested: Bool {
        ProcessInfo.processInfo.arguments.contains("-useSampleData")
    }

    static func makeContainer() throws -> ModelContainer {
        let container = try AppDatabase.open(inMemory: true)
        let context = ModelContext(container)
        let today = Calendar.billing.startOfDay(for: Date())
        let categories = DefaultCategories.all.filter { $0.direction == .expense }

        for day in 0..<60 {
            let category = categories[day * 7 % categories.count]
            let offset = -day * 86_400 + (8 + day % 12) * 3600
            context.insert(BillTransaction(record: TransactionRecord(
                date: today.addingTimeInterval(Double(offset)),
                amountCents: 800 + (day * 3779) % 9000,
                direction: .expense,
                counterparty: "虚构商户\(day)",
                channel: day % 3 == 0 ? .alipay : .wechat,
                source: .manual,
                status: .confirmed,
                categoryID: category.id
            )))
        }
        context.insert(BillTransaction(record: TransactionRecord(
            date: today.addingTimeInterval(9 * 3600), amountCents: 15_000, direction: .income,
            counterparty: "虚构公司", channel: .bank, source: .manual, status: .confirmed, categoryID: "income.salary"
        )))
        context.insert(BillTransaction(record: pendingRecord))
        try context.save()
        return container
    }

    private static var pendingRecord: TransactionRecord {
        TransactionRecord(
            id: UUID(uuidString: pendingID) ?? UUID(),
            date: Calendar.billing.startOfDay(for: Date()).addingTimeInterval(12 * 3600),
            amountCents: 1250, direction: .expense,
            counterparty: "云朵便利店", channel: .wechat, source: .screenshot, status: .pending
        )
    }

    /// 延迟几秒发出待补全通知，让测试有时间先关闭 App。
    static func sendNotificationIfRequested() async {
        guard ProcessInfo.processInfo.arguments.contains("-sendSampleNotification") else { return }
        await NotificationManager.shared.notify(about: pendingRecord, isDuplicate: false, delay: 8)
    }
}
#endif
