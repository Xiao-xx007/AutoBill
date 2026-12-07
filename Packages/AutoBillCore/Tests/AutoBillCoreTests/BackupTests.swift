import XCTest
@testable import AutoBillCore

final class BackupTests: XCTestCase {
    private let date = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeRecord(amountCents: Int = 1250) -> TransactionRecord {
        TransactionRecord(
            date: date,
            amountCents: amountCents,
            direction: .expense,
            counterparty: "测试小店",
            product: "虚构商品",
            channel: .wechat,
            source: .manual,
            status: .confirmed,
            categoryID: "expense.food",
            note: "第一行\n第二行",
            orderNo: "TEST0001",
            createdAt: date
        )
    }

    private func makeDocument(_ records: [TransactionRecord]) -> BackupDocument {
        BackupDocument(exportedAt: date, categories: DefaultCategories.all, transactions: records)
    }

    private func assertDecodeFails(_ data: Data, _ expected: BackupError, line: UInt = #line) {
        XCTAssertThrowsError(try BackupCodec.decode(data), line: line) { error in
            XCTAssertEqual(error as? BackupError, expected, line: line)
        }
    }

    func testRoundTrip() throws {
        let document = makeDocument([makeRecord(), makeRecord(amountCents: 1)])
        XCTAssertEqual(try BackupCodec.decode(BackupCodec.encode(document)), document)
    }

    func testRejectsUnrelatedFiles() {
        assertDecodeFails(Data("hello".utf8), .notABackup)
        assertDecodeFails(Data("{}".utf8), .notABackup)
        assertDecodeFails(Data(#"{"format":"something","version":1}"#.utf8), .notABackup)
    }

    func testRejectsNewerVersionAndDamagedContent() {
        assertDecodeFails(Data(#"{"format":"autobill-backup","version":99}"#.utf8), .unsupportedVersion(99))
        assertDecodeFails(Data(#"{"format":"autobill-backup","version":1}"#.utf8), .damaged)
    }

    func testRejectsInvalidAmounts() throws {
        for amount in [0, -1, Money.maxTransactionCents + 1] {
            let data = try BackupCodec.encode(makeDocument([makeRecord(amountCents: amount)]))
            assertDecodeFails(data, .invalidAmount)
        }
    }

    func testRejectsDuplicateIDs() throws {
        let record = makeRecord()
        assertDecodeFails(try BackupCodec.encode(makeDocument([record, record])), .duplicateID)
    }

    func testDefaultCategoryIDsAreUnique() {
        XCTAssertEqual(Set(DefaultCategories.all.map(\.id)).count, DefaultCategories.all.count)
    }
}
