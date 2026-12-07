import Foundation

public struct DayGroup<Item>: Identifiable {
    /// 当天零点。
    public let day: Date
    public let items: [Item]

    public var id: Date { day }
}

public enum DayGrouping {
    /// 按自然日分组，日期新的在前；组内保持传入顺序。
    public static func group<Item>(
        _ items: [Item],
        calendar: Calendar,
        date: (Item) -> Date
    ) -> [DayGroup<Item>] {
        let grouped = Dictionary(grouping: items) { calendar.startOfDay(for: date($0)) }
        return grouped
            .map { DayGroup(day: $0.key, items: $0.value) }
            .sorted { $0.day > $1.day }
    }
}
