import Foundation

// 注意：以下枚举的原始值会写入数据库和备份文件，不要修改已有的值。

public enum TransactionDirection: String, Codable, CaseIterable, Sendable {
    case expense
    case income

    public var displayName: String {
        switch self {
        case .expense: return "支出"
        case .income: return "收入"
        }
    }
}

public enum TransactionChannel: String, Codable, CaseIterable, Sendable {
    case wechat
    case alipay
    case bank
    case manual
    case other

    public var displayName: String {
        switch self {
        case .wechat: return "微信"
        case .alipay: return "支付宝"
        case .bank: return "银行卡"
        case .manual: return "手动"
        case .other: return "其他"
        }
    }
}

public enum TransactionSource: String, Codable, CaseIterable, Sendable {
    case screenshot
    case csv
    case manual
    case sms

    public var displayName: String {
        switch self {
        case .screenshot: return "截图识别"
        case .csv: return "账单导入"
        case .manual: return "手动记账"
        case .sms: return "短信"
        }
    }
}

public enum TransactionStatus: String, Codable, CaseIterable, Sendable {
    case pending
    case confirmed

    public var displayName: String {
        switch self {
        case .pending: return "待补全"
        case .confirmed: return "已确认"
        }
    }
}

/// 与数据库无关的账目值类型，用于备份、统计和去重。
public struct TransactionRecord: Codable, Equatable, Sendable {
    public var id: UUID
    public var date: Date
    /// 金额，单位为分，恒为正数；收支方向由 direction 表示。
    public var amountCents: Int
    public var direction: TransactionDirection
    public var counterparty: String
    public var product: String
    public var channel: TransactionChannel
    public var source: TransactionSource
    public var status: TransactionStatus
    public var categoryID: String?
    public var note: String
    public var orderNo: String?
    public var rawText: String?
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        date: Date,
        amountCents: Int,
        direction: TransactionDirection,
        counterparty: String = "",
        product: String = "",
        channel: TransactionChannel,
        source: TransactionSource,
        status: TransactionStatus,
        categoryID: String? = nil,
        note: String = "",
        orderNo: String? = nil,
        rawText: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.date = date
        self.amountCents = amountCents
        self.direction = direction
        self.counterparty = counterparty
        self.product = product
        self.channel = channel
        self.source = source
        self.status = status
        self.categoryID = categoryID
        self.note = note
        self.orderNo = orderNo
        self.rawText = rawText
        self.createdAt = createdAt
    }
}

public struct CategoryRecord: Codable, Equatable, Sendable {
    /// 稳定标识，例如 "expense.food"。不同设备上的内置分类标识一致。
    public var id: String
    public var name: String
    /// SF Symbols 图标名。
    public var icon: String
    public var direction: TransactionDirection
    public var sortOrder: Int

    public init(id: String, name: String, icon: String, direction: TransactionDirection, sortOrder: Int) {
        self.id = id
        self.name = name
        self.icon = icon
        self.direction = direction
        self.sortOrder = sortOrder
    }
}

public enum DefaultCategories {
    public static let all: [CategoryRecord] = [
        CategoryRecord(id: "expense.food", name: "餐饮", icon: "fork.knife", direction: .expense, sortOrder: 0),
        CategoryRecord(id: "expense.transport", name: "交通", icon: "car", direction: .expense, sortOrder: 1),
        CategoryRecord(id: "expense.shopping", name: "购物", icon: "bag", direction: .expense, sortOrder: 2),
        CategoryRecord(id: "expense.daily", name: "日用", icon: "basket", direction: .expense, sortOrder: 3),
        CategoryRecord(id: "expense.entertainment", name: "娱乐", icon: "gamecontroller", direction: .expense, sortOrder: 4),
        CategoryRecord(id: "expense.telecom", name: "通讯", icon: "phone", direction: .expense, sortOrder: 5),
        CategoryRecord(id: "expense.medical", name: "医疗", icon: "cross.case", direction: .expense, sortOrder: 6),
        CategoryRecord(id: "expense.education", name: "教育", icon: "book", direction: .expense, sortOrder: 7),
        CategoryRecord(id: "expense.housing", name: "住房", icon: "house", direction: .expense, sortOrder: 8),
        CategoryRecord(id: "expense.transfer", name: "转账红包", icon: "envelope", direction: .expense, sortOrder: 9),
        CategoryRecord(id: "expense.other", name: "其他", icon: "ellipsis.circle", direction: .expense, sortOrder: 10),
        CategoryRecord(id: "income.salary", name: "工资", icon: "banknote", direction: .income, sortOrder: 100),
        CategoryRecord(id: "income.bonus", name: "奖金", icon: "gift", direction: .income, sortOrder: 101),
        CategoryRecord(id: "income.transfer", name: "转账红包", icon: "envelope", direction: .income, sortOrder: 102),
        CategoryRecord(id: "income.refund", name: "退款", icon: "arrow.uturn.backward", direction: .income, sortOrder: 103),
        CategoryRecord(id: "income.investment", name: "理财", icon: "chart.line.uptrend.xyaxis", direction: .income, sortOrder: 104),
        CategoryRecord(id: "income.other", name: "其他", icon: "ellipsis.circle", direction: .income, sortOrder: 105)
    ]
}
