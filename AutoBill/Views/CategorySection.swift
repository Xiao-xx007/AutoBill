import AutoBillCore
import Charts
import SwiftUI

/// 环形图、分类列表和所选分类的明细。
struct CategorySection: View {
    /// 区分「没选中」和「选中了未分类」。
    private struct Selection: Equatable {
        let categoryID: String?
    }

    let report: StatsReport
    let transactions: [BillTransaction]
    let categories: [BillCategory]

    @Environment(AppRouter.self) private var router
    @State private var direction = TransactionDirection.expense
    @State private var selection: Selection?

    var body: some View {
        Section("分类占比") {
            Picker("占比内容", selection: $direction) {
                ForEach(TransactionDirection.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            .pickerStyle(.segmented)
            .onChange(of: direction) { selection = nil }
            .onChange(of: [report.start, report.end]) { selection = nil }

            if totals.isEmpty {
                Text("这段时间没有\(direction.displayName)")
                    .foregroundStyle(.secondary)
            } else {
                chart
                    .frame(height: 230)
                    .padding(.vertical, 8)
                ForEach(totals, id: \.categoryID) { total in
                    categoryRow(total)
                }
            }
        }
        if let selection, selectedTotal != nil {
            Section("\(name(selection.categoryID)) · 明细") {
                ForEach(details(selection)) { transaction in
                    TransactionListRow(
                        transaction: transaction,
                        category: category(transaction.categoryID),
                        showsDate: true
                    ) {
                        router.editorTarget = .existing(transaction)
                    }
                }
            }
        }
    }

    private var chart: some View {
        Chart(slices, id: \.categoryID) { slice in
            SectorMark(
                angle: .value("金额", Double(slice.cents)),
                innerRadius: .ratio(0.62),
                angularInset: 1
            )
            .foregroundStyle(ChartPalette.color(for: slice.categoryID))
            .opacity(selection == nil || isSelected(slice) ? 1 : 0.35)
            .accessibilityLabel(name(slice.categoryID))
            .accessibilityValue("¥" + Money.format(cents: slice.cents))
        }
        // 系统的 chartAngleSelection 在 List 里收不到点击，所以自己按位置换算扇区。
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        if let plotFrame = proxy.plotFrame {
                            selectSlice(at: location, in: geometry[plotFrame])
                        }
                    }
            }
        }
        .overlay {
            VStack(spacing: 2) {
                Text(selectedTotal.map { name($0.categoryID) } ?? "总\(direction.displayName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(Money.format(cents: selectedTotal?.cents ?? sum))
                    .font(.title3.bold().monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .frame(width: 120)
            .allowsHitTesting(false)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("categoryChart")
    }

    private func categoryRow(_ total: CategoryTotal) -> some View {
        Button {
            selection = isSelected(total) ? nil : Selection(categoryID: total.categoryID)
        } label: {
            HStack(spacing: 10) {
                Circle()
                    .fill(ChartPalette.color(for: total.categoryID))
                    .frame(width: 10, height: 10)
                Image(systemName: category(total.categoryID)?.icon ?? "questionmark.circle")
                    .frame(width: 24)
                    .accessibilityHidden(true)
                Text(name(total.categoryID))
                Text("\(total.count) 笔")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                VStack(alignment: .trailing) {
                    Text(Money.format(cents: total.cents))
                    Text(percent(total))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .monospacedDigit()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(isSelected(total) ? Color.accentColor.opacity(0.12) : nil)
        .accessibilityAddTraits(isSelected(total) ? .isSelected : [])
    }

    // MARK: - 数据

    private var totals: [CategoryTotal] {
        direction == .expense ? report.expenseCategories : report.incomeCategories
    }

    /// 扇区按固定的分类顺序排列，保证相邻颜色可区分；列表仍按金额排序。
    private var slices: [CategoryTotal] {
        totals.sorted { order($0) < order($1) }
    }

    private var sum: Int { totals.reduce(0) { $0 + $1.cents } }

    private var selectedTotal: CategoryTotal? { totals.first { isSelected($0) } }

    private func order(_ total: CategoryTotal) -> Int {
        category(total.categoryID)?.sortOrder ?? Int.max
    }

    private func isSelected(_ total: CategoryTotal) -> Bool {
        selection == Selection(categoryID: total.categoryID)
    }

    /// 扇区从正上方开始顺时针排列。点圆环选中，点中间取消。
    private func selectSlice(at location: CGPoint, in frame: CGRect) {
        let dx = location.x - frame.midX
        let dy = location.y - frame.midY
        let radius = min(frame.width, frame.height) / 2
        let distance = hypot(dx, dy)
        guard distance <= radius else { return }
        guard distance >= radius * 0.55 else {
            selection = nil
            return
        }

        var turn = atan2(dx, -dy) / (2 * .pi)
        if turn < 0 { turn += 1 }
        let target = turn * Double(sum)
        var upper = 0.0
        for slice in slices {
            upper += Double(slice.cents)
            if target <= upper {
                selection = Selection(categoryID: slice.categoryID)
                return
            }
        }
    }

    private func details(_ selection: Selection) -> [BillTransaction] {
        transactions.filter { $0.direction == direction && $0.categoryID == selection.categoryID }
    }

    private func category(_ id: String?) -> BillCategory? {
        categories.first { $0.id == id }
    }

    private func name(_ id: String?) -> String {
        category(id)?.name ?? "未分类"
    }

    private func percent(_ total: CategoryTotal) -> String {
        (Double(total.cents) / Double(max(sum, 1))).formatted(.percent.precision(.fractionLength(1)))
    }
}
