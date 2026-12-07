import AutoBillCore
import Foundation
import SwiftData

struct RestoreSummary: Equatable {
    var added = 0
    var updated = 0
}

enum BackupService {
    static func makeDocument(from context: ModelContext) throws -> BackupDocument {
        let transactions = try context.fetch(
            FetchDescriptor<BillTransaction>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        )
        let categories = try context.fetch(
            FetchDescriptor<BillCategory>(sortBy: [SortDescriptor(\.sortOrder)])
        )
        return BackupDocument(
            exportedAt: Date(),
            categories: categories.map(\.record),
            transactions: transactions.map(\.record)
        )
    }

    /// 合并恢复：同一笔账目（id 相同）以备份为准，其余新增；本机多出来的账目保留。
    static func restore(_ document: BackupDocument, into context: ModelContext) throws -> RestoreSummary {
        var categoriesByID: [String: BillCategory] = [:]
        for category in try context.fetch(FetchDescriptor<BillCategory>()) {
            categoriesByID[category.id] = category
        }
        var transactionsByID: [UUID: BillTransaction] = [:]
        for transaction in try context.fetch(FetchDescriptor<BillTransaction>()) {
            transactionsByID[transaction.id] = transaction
        }

        for record in document.categories {
            if let existing = categoriesByID[record.id] {
                existing.apply(record)
            } else {
                context.insert(BillCategory(record: record))
            }
        }

        var summary = RestoreSummary()
        for record in document.transactions {
            if let existing = transactionsByID[record.id] {
                existing.apply(record)
                summary.updated += 1
            } else {
                context.insert(BillTransaction(record: record))
                summary.added += 1
            }
        }
        try context.saveOrRollback()
        return summary
    }

    // MARK: - 导出文件

    private static var exportDirectory: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Exports", isDirectory: true)
    }

    /// 删除以前导出的临时文件，避免账单数据长期留在临时目录。
    static func removeOldExports() {
        try? FileManager.default.removeItem(at: exportDirectory)
    }

    static func writeJSON(from context: ModelContext) throws -> URL {
        let data = try BackupCodec.encode(makeDocument(from: context))
        return try write(data, name: "AutoBill-backup", fileExtension: "json")
    }

    static func writeCSV(from context: ModelContext) throws -> URL {
        let document = try makeDocument(from: context)
        let csv = CSVExporter.export(
            transactions: document.transactions,
            categories: document.categories,
            timeZone: .current
        )
        return try write(Data(csv.utf8), name: "AutoBill-export", fileExtension: "csv")
    }

    private static func write(_ data: Data, name: String, fileExtension: String) throws -> URL {
        removeOldExports()
        try FileManager.default.createDirectory(at: exportDirectory, withIntermediateDirectories: true)

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let fileName = "\(name)-\(formatter.string(from: Date())).\(fileExtension)"

        let url = exportDirectory.appendingPathComponent(fileName)
        try data.write(to: url, options: .atomic)
        return url
    }
}
