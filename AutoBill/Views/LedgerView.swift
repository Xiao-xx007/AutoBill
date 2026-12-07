import AutoBillCore
import SwiftData
import SwiftUI

struct LedgerView: View {
    @Query(sort: \BillTransaction.date, order: .reverse)
    private var transactions: [BillTransaction]
    @Query private var categories: [BillCategory]

    @State private var editorTarget: EditorTarget?

    var body: some View {
        NavigationStack {
            List {
                ForEach(groups) { group in
                    Section {
                        ForEach(group.items) { transaction in
                            TransactionListRow(
                                transaction: transaction,
                                category: category(for: transaction)
                            ) {
                                editorTarget = .existing(transaction)
                            }
                        }
                    } header: {
                        DayHeader(day: group.day, transactions: group.items)
                    }
                }
            }
            .overlay {
                if transactions.isEmpty {
                    ContentUnavailableView(
                        "还没有账目",
                        systemImage: "yensign.circle",
                        description: Text("点右上角的加号记第一笔")
                    )
                }
            }
            .navigationTitle("账目")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        editorTarget = .new
                    } label: {
                        Label("记一笔", systemImage: "plus")
                    }
                }
            }
            .sheet(item: $editorTarget) { target in
                TransactionEditorView(transaction: target.transaction)
            }
        }
    }

    private var groups: [DayGroup<BillTransaction>] {
        DayGrouping.group(transactions, calendar: .current) { $0.date }
    }

    private func category(for transaction: BillTransaction) -> BillCategory? {
        categories.first { $0.id == transaction.categoryID }
    }
}

private struct DayHeader: View {
    let day: Date
    let transactions: [BillTransaction]

    var body: some View {
        HStack {
            Text(day, format: .dateTime.year().month().day().weekday())
            Spacer()
            Text(totals)
                .monospacedDigit()
        }
    }

    private var totals: String {
        var parts: [String] = []
        let expense = total(.expense)
        let income = total(.income)
        if expense > 0 { parts.append("支 " + Money.format(cents: expense)) }
        if income > 0 { parts.append("收 " + Money.format(cents: income)) }
        return parts.joined(separator: "  ")
    }

    private func total(_ direction: TransactionDirection) -> Int {
        transactions.filter { $0.direction == direction }.reduce(0) { $0 + $1.amountCents }
    }
}
