import Foundation

public enum StatsPeriod: String, CaseIterable, Sendable {
    case day
    case week
    case month
    case year

    public var displayName: String {
        switch self {
        case .day: return "日"
        case .week: return "周"
        case .month: return "月"
        case .year: return "年"
        }
    }
}

/// 柱状图的一根柱：日=小时、周=星期几、月=几号、年=几月。
public struct StatsBucket: Equatable, Sendable, Identifiable {
    /// 从 0 开始的序号。
    public let index: Int
    public let label: String
    public var expenseCents = 0
    public var incomeCents = 0

    public var id: Int { index }
}

public struct CategoryTotal: Equatable, Sendable {
    /// nil 表示还没选分类。
    public let categoryID: String?
    public let cents: Int
    public let count: Int
}

public struct StatsReport: Equatable, Sendable {
    /// 周期起点（含）。
    public let start: Date
    /// 周期终点（不含）。
    public let end: Date
    public let buckets: [StatsBucket]
    /// 金额大的在前。
    public let expenseCategories: [CategoryTotal]
    public let incomeCategories: [CategoryTotal]

    public var expenseCents: Int { expenseCategories.reduce(0) { $0 + $1.cents } }
    public var incomeCents: Int { incomeCategories.reduce(0) { $0 + $1.cents } }
    public var balanceCents: Int { incomeCents - expenseCents }

    public func contains(_ date: Date) -> Bool {
        date >= start && date < end
    }
}

/// 统计聚合。calendar 应为公历，时区由调用方设置；周固定从周一开始。
public struct StatsCalculator {
    public let calendar: Calendar

    public init(calendar: Calendar) {
        self.calendar = calendar
    }

    public func report(
        for transactions: [TransactionRecord],
        period: StatsPeriod,
        containing date: Date
    ) -> StatsReport {
        let start = periodStart(period, containing: date)
        let end = shift(start, period: period, by: 1)
        var buckets = emptyBuckets(period, start: start)
        var totals: [TransactionDirection: [String?: (cents: Int, count: Int)]] = [:]

        for item in transactions where item.date >= start && item.date < end {
            let index = bucketIndex(period, date: item.date)
            switch item.direction {
            case .expense: buckets[index].expenseCents += item.amountCents
            case .income: buckets[index].incomeCents += item.amountCents
            }
            let old = totals[item.direction]?[item.categoryID] ?? (cents: 0, count: 0)
            totals[item.direction, default: [:]][item.categoryID] = (old.cents + item.amountCents, old.count + 1)
        }

        return StatsReport(
            start: start,
            end: end,
            buckets: buckets,
            expenseCategories: sorted(totals[.expense] ?? [:]),
            incomeCategories: sorted(totals[.income] ?? [:])
        )
    }

    public func periodStart(_ period: StatsPeriod, containing date: Date) -> Date {
        let startOfDay = calendar.startOfDay(for: date)
        switch period {
        case .day:
            return startOfDay
        case .week:
            return adding(.day, value: -mondayBasedWeekday(date), to: startOfDay)
        case .month:
            return calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? startOfDay
        case .year:
            return calendar.date(from: calendar.dateComponents([.year], from: date)) ?? startOfDay
        }
    }

    /// 前后切换周期。先回到周期起点再移动，避免 31 号切到小月时出错。
    public func shift(_ date: Date, period: StatsPeriod, by value: Int) -> Date {
        let start = periodStart(period, containing: date)
        switch period {
        case .day: return adding(.day, value: value, to: start)
        case .week: return adding(.day, value: value * 7, to: start)
        case .month: return adding(.month, value: value, to: start)
        case .year: return adding(.year, value: value, to: start)
        }
    }

    public func title(_ period: StatsPeriod, containing date: Date) -> String {
        let start = periodStart(period, containing: date)
        let first = calendar.dateComponents([.year, .month, .day], from: start)
        let year = first.year ?? 0
        let month = first.month ?? 0
        let day = first.day ?? 0
        switch period {
        case .day:
            return "\(year)年\(month)月\(day)日"
        case .week:
            let last = calendar.dateComponents([.year, .month, .day], from: adding(.day, value: 6, to: start))
            let lastYear = last.year ?? 0
            let yearPrefix = lastYear == year ? "" : "\(lastYear)年"
            return "\(year)年\(month)月\(day)日 – \(yearPrefix)\(last.month ?? 0)月\(last.day ?? 0)日"
        case .month:
            return "\(year)年\(month)月"
        case .year:
            return "\(year)年"
        }
    }

    // MARK: - 私有

    private func adding(_ component: Calendar.Component, value: Int, to date: Date) -> Date {
        calendar.date(byAdding: component, value: value, to: date) ?? date
    }

    /// 周一 = 0 … 周日 = 6。
    private func mondayBasedWeekday(_ date: Date) -> Int {
        (calendar.component(.weekday, from: date) + 5) % 7
    }

    private func bucketIndex(_ period: StatsPeriod, date: Date) -> Int {
        switch period {
        case .day: return calendar.component(.hour, from: date)
        case .week: return mondayBasedWeekday(date)
        case .month: return calendar.component(.day, from: date) - 1
        case .year: return calendar.component(.month, from: date) - 1
        }
    }

    private func emptyBuckets(_ period: StatsPeriod, start: Date) -> [StatsBucket] {
        let labels: [String]
        switch period {
        case .day:
            labels = (0..<24).map { "\($0)时" }
        case .week:
            labels = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]
        case .month:
            let count = calendar.range(of: .day, in: .month, for: start)?.count ?? 31
            labels = (1...count).map { "\($0)日" }
        case .year:
            labels = (1...12).map { "\($0)月" }
        }
        return labels.enumerated().map { StatsBucket(index: $0.offset, label: $0.element) }
    }

    private func sorted(_ totals: [String?: (cents: Int, count: Int)]) -> [CategoryTotal] {
        totals
            .map { CategoryTotal(categoryID: $0.key, cents: $0.value.cents, count: $0.value.count) }
            .sorted { ($0.cents, $1.categoryID ?? "") > ($1.cents, $0.categoryID ?? "") }
    }
}
