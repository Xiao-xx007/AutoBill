import AutoBillCore
import SwiftData
import SwiftUI

struct StatsView: View {
    @Query(sort: \BillTransaction.date, order: .reverse)
    private var transactions: [BillTransaction]
    @Query(sort: \BillCategory.sortOrder) private var categories: [BillCategory]

    @State private var period = StatsPeriod.month
    @State private var anchor = Date()

    private var calculator: StatsCalculator { StatsCalculator(calendar: .billing) }

    var body: some View {
        let report = calculator.report(for: transactions.map(\.record), period: period, containing: anchor)
        NavigationStack {
            List {
                Section {
                    periodControls
                }
                Section {
                    SummaryCard(report: report)
                }
                TrendSection(report: report, period: period)
                CategorySection(
                    report: report,
                    transactions: transactions.filter { report.contains($0.date) },
                    categories: categories
                )
            }
            .navigationTitle("统计")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("今天") { anchor = Date() }
                        .disabled(report.contains(Date()))
                }
            }
        }
    }

    @ViewBuilder
    private var periodControls: some View {
        Picker("周期", selection: $period) {
            ForEach(StatsPeriod.allCases, id: \.self) { period in
                Text(period.displayName).tag(period)
            }
        }
        .pickerStyle(.segmented)
        HStack {
            Button { move(-1) } label: {
                Label("上一个周期", systemImage: "chevron.left")
            }
            Spacer()
            Text(calculator.title(period, containing: anchor))
                .font(.headline)
                .accessibilityIdentifier("periodTitle")
            Spacer()
            Button { move(1) } label: {
                Label("下一个周期", systemImage: "chevron.right")
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }

    private func move(_ value: Int) {
        anchor = calculator.shift(anchor, period: period, by: value)
    }
}

private struct SummaryCard: View {
    let report: StatsReport

    var body: some View {
        HStack(alignment: .top) {
            item("支出", report.expenseCents)
            item("收入", report.incomeCents)
            item("结余", report.balanceCents)
        }
        .padding(.vertical, 4)
    }

    private func item(_ title: String, _ cents: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(Money.format(cents: cents))
                .font(.headline.monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
