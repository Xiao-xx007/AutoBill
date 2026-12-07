import Foundation

/// 完整备份文件的内容。
public struct BackupDocument: Codable, Equatable, Sendable {
    public static let formatName = "autobill-backup"
    public static let currentVersion = 1

    public var format: String
    public var version: Int
    public var exportedAt: Date
    public var categories: [CategoryRecord]
    public var transactions: [TransactionRecord]

    public init(exportedAt: Date, categories: [CategoryRecord], transactions: [TransactionRecord]) {
        self.format = BackupDocument.formatName
        self.version = BackupDocument.currentVersion
        self.exportedAt = exportedAt
        self.categories = categories
        self.transactions = transactions
    }
}

public enum BackupError: LocalizedError, Equatable {
    case notABackup
    case unsupportedVersion(Int)
    case damaged
    case invalidAmount
    case duplicateID

    public var errorDescription: String? {
        switch self {
        case .notABackup: return "这不是 AutoBill 的备份文件。"
        case .unsupportedVersion(let version): return "备份版本（\(version)）不受支持，请先更新 App。"
        case .damaged: return "备份文件已损坏或内容不完整。"
        case .invalidAmount: return "备份中有金额不合法的账目。"
        case .duplicateID: return "备份中有重复的账目或分类。"
        }
    }
}

public enum BackupCodec {
    private struct Header: Decodable {
        var format: String
        var version: Int
    }

    public static func encode(_ document: BackupDocument) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(document)
    }

    /// 解码并完整校验；任何一条数据不合法都会抛错，避免只恢复一半。
    public static func decode(_ data: Data) throws -> BackupDocument {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        guard let header = try? decoder.decode(Header.self, from: data),
              header.format == BackupDocument.formatName else {
            throw BackupError.notABackup
        }
        guard header.version == BackupDocument.currentVersion else {
            throw BackupError.unsupportedVersion(header.version)
        }
        guard let document = try? decoder.decode(BackupDocument.self, from: data) else {
            throw BackupError.damaged
        }
        guard document.transactions.allSatisfy({ Money.isValidTransactionAmount($0.amountCents) }) else {
            throw BackupError.invalidAmount
        }
        guard Set(document.transactions.map(\.id)).count == document.transactions.count,
              Set(document.categories.map(\.id)).count == document.categories.count else {
            throw BackupError.duplicateID
        }
        return document
    }
}
