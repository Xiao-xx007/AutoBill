import AutoBillCore
import SwiftData
import XCTest
@testable import AutoBill

@MainActor
final class BackupServiceTests: XCTestCase {
    private func makeRecord(note: String) -> TransactionRecord {
        TransactionRecord(
            date: Date(timeIntervalSince1970: 1_800_000_000),
            amountCents: 990,
            direction: .expense,
            counterparty: "虚构商户",
            channel: .wechat,
            source: .manual,
            status: .confirmed,
            categoryID: "expense.food",
            note: note,
            createdAt: Date(timeIntervalSince1970: 1_800_000_000)
        )
    }

    func testBackupRestoresIntoEmptyDatabase() throws {
        let source = try AppDatabase.open(inMemory: true)
        let record = makeRecord(note: "原备注")
        source.mainContext.insert(BillTransaction(record: record))
        try source.mainContext.save()
        let data = try Data(contentsOf: BackupService.writeJSON(from: source.mainContext))

        let target = try AppDatabase.open(inMemory: true)
        let summary = try BackupService.restore(BackupCodec.decode(data), into: target.mainContext)

        XCTAssertEqual(summary, RestoreSummary(added: 1, updated: 0))
        let restored = try BackupService.makeDocument(from: target.mainContext)
        XCTAssertEqual(restored.transactions, [record])
        XCTAssertEqual(restored.categories, DefaultCategories.all)
    }

    func testRestoreOverwritesSameIDAndKeepsLocalExtras() throws {
        let container = try AppDatabase.open(inMemory: true)
        let context = container.mainContext
        let record = makeRecord(note: "备份里的备注")
        var edited = record
        edited.note = "后来改的备注"
        let extra = makeRecord(note: "本机独有")
        context.insert(BillTransaction(record: edited))
        context.insert(BillTransaction(record: extra))
        try context.save()

        let document = BackupDocument(exportedAt: Date(), categories: [], transactions: [record])
        let summary = try BackupService.restore(document, into: context)

        XCTAssertEqual(summary, RestoreSummary(added: 0, updated: 1))
        let notes = try BackupService.makeDocument(from: context).transactions.map(\.note)
        XCTAssertEqual(Set(notes), ["备份里的备注", "本机独有"])
        XCTAssertEqual(notes.count, 2)
    }
}
