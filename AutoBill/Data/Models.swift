import AutoBillCore
import Foundation
import SwiftData

// 命名加 Bill 前缀，避免与 SwiftUI.Transaction 和 ObjectiveC 的 Category 冲突。
// 枚举以原始字符串存储，便于 #Predicate 查询。

@Model
final class BillTransaction {
    @Attribute(.unique) var id: UUID
    var date: Date
    var amountCents: Int
    var directionRaw: String
    var counterparty: String
    var product: String
    var channelRaw: String
    var sourceRaw: String
    var statusRaw: String
    var categoryID: String?
    var note: String
    var orderNo: String?
    var rawText: String?
    var createdAt: Date

    init(record: TransactionRecord) {
        self.id = record.id
        self.date = record.date
        self.amountCents = record.amountCents
        self.directionRaw = record.direction.rawValue
        self.counterparty = record.counterparty
        self.product = record.product
        self.channelRaw = record.channel.rawValue
        self.sourceRaw = record.source.rawValue
        self.statusRaw = record.status.rawValue
        self.categoryID = record.categoryID
        self.note = record.note
        self.orderNo = record.orderNo
        self.rawText = record.rawText
        self.createdAt = record.createdAt
    }

    /// 用 record 覆盖除 id 以外的全部字段。
    func apply(_ record: TransactionRecord) {
        date = record.date
        amountCents = record.amountCents
        directionRaw = record.direction.rawValue
        counterparty = record.counterparty
        product = record.product
        channelRaw = record.channel.rawValue
        sourceRaw = record.source.rawValue
        statusRaw = record.status.rawValue
        categoryID = record.categoryID
        note = record.note
        orderNo = record.orderNo
        rawText = record.rawText
        createdAt = record.createdAt
    }
}

extension BillTransaction {
    var direction: TransactionDirection {
        TransactionDirection(rawValue: directionRaw) ?? .expense
    }

    var channel: TransactionChannel {
        TransactionChannel(rawValue: channelRaw) ?? .other
    }

    var source: TransactionSource {
        TransactionSource(rawValue: sourceRaw) ?? .manual
    }

    var status: TransactionStatus {
        TransactionStatus(rawValue: statusRaw) ?? .pending
    }

    var record: TransactionRecord {
        TransactionRecord(
            id: id,
            date: date,
            amountCents: amountCents,
            direction: direction,
            counterparty: counterparty,
            product: product,
            channel: channel,
            source: source,
            status: status,
            categoryID: categoryID,
            note: note,
            orderNo: orderNo,
            rawText: rawText,
            createdAt: createdAt
        )
    }
}

@Model
final class BillCategory {
    @Attribute(.unique) var id: String
    var name: String
    var icon: String
    var directionRaw: String
    var sortOrder: Int

    init(record: CategoryRecord) {
        self.id = record.id
        self.name = record.name
        self.icon = record.icon
        self.directionRaw = record.direction.rawValue
        self.sortOrder = record.sortOrder
    }

    func apply(_ record: CategoryRecord) {
        name = record.name
        icon = record.icon
        directionRaw = record.direction.rawValue
        sortOrder = record.sortOrder
    }
}

extension BillCategory {
    var direction: TransactionDirection {
        TransactionDirection(rawValue: directionRaw) ?? .expense
    }

    var record: CategoryRecord {
        CategoryRecord(id: id, name: name, icon: icon, direction: direction, sortOrder: sortOrder)
    }
}
