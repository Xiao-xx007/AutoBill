import AutoBillCore
import Charts
import SwiftUI

/// 柱状图。选中状态放在这里，拖动时不会重算整页统计。
struct TrendSection: View {
    private enum Filter: String, CaseIterable {
        case expense = "支出"
        case income = "收入"
        case both = "两者"

        var directions: [TransactionDirection] {
            switch self {
            case .expense: return [.expense]
            case .income: return [.income]
            case .both: return [.expense, .income]
            }
        }
    }

    let report: StatsReport
    let period: StatsPeriod

    @State private var filter = Filter.expense
    @State private var selectedLabel: String?

    var body: some View {
        Section("趋势") {
            Picker("柱状图内容", selection: $filter) {
                ForEach(Filter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("trendFilter")
            .onChange(of: [report.start, report.end]) { selectedLabel = nil }
            Text(caption)
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
            chart
                .frame(height: 220)
        }
        .listRowSeparator(.hidden)
    }

    private var chart: some View {
        Chart {
            ForEach(report.buckets) { bucket in
                ForEach(filter.directions, id: \.self) { direction in
                    BarMark(
                        x: .value("时间", bucket.label),
                        // 只有画图时才转成浮点数。
                        y: .value("金额", Double(cents(bucket, direction)) / 100)
                    )
                    .position(by: .value("类型", direction.displayName))
                    .foregroundStyle(by: .value("类型", direction.displayName))
                    .cornerRadius(3)
                    .opacity(selectedLabel == nil || selectedLabel == bucket.label ? 1 : 0.35)
                }
            }
        }
        .chartForegroundStyleScale([
            TransactionDirection.expense.displayName: ChartPalette.expense,
            TransactionDirection.income.displayName: ChartPalette.income
        ])
        .chartLegend(filter == .both ? .visible : .hidden)
        .chartXScale(domain: report.buckets.map(\.label))
        .chartXAxis {
            AxisMarks(values: axisLabels) { _ in
                AxisValueLabel()
            }
        }
        .chartXSelection(value: $selectedLabel)
    }

    /// 柱子窄时只标几个刻度，并避开两端，否则文字会被截断。
    private var axisLabels: [String] {
        let shown: [Int]
        switch period {
        case .day: shown = [6, 12, 18]
        case .week: shown = Array(0..<7)
        case .month: shown = [4, 9, 14, 19, 24]
        case .year: shown = [0, 2, 4, 6, 8, 10]
        }
        return report.buckets.filter { shown.contains($0.index) }.map(\.label)
    }

    private var caption: String {
        guard let bucket = report.buckets.first(where: { $0.label == selectedLabel }) else {
            return total == 0 ? "这段时间没有记录" : "按住柱子查看金额"
        }
        let amounts = filter.directions.map { direction in
            "\(direction.displayName) ¥\(Money.format(cents: cents(bucket, direction)))"
        }
        return ([bucket.label] + amounts).joined(separator: "  ")
    }

    private var total: Int {
        report.buckets.reduce(0) { sum, bucket in
            sum + filter.directions.reduce(0) { $0 + cents(bucket, $1) }
        }
    }

    private func cents(_ bucket: StatsBucket, _ direction: TransactionDirection) -> Int {
        direction == .expense ? bucket.expenseCents : bucket.incomeCents
    }
}
