import SwiftData
import SwiftUI

struct InboxView: View {
    @Query(
        filter: #Predicate<BillTransaction> { $0.statusRaw == "pending" },
        sort: \BillTransaction.date,
        order: .reverse
    )
    private var pending: [BillTransaction]
    @Query private var categories: [BillCategory]

    @State private var editorTarget: EditorTarget?

    var body: some View {
        NavigationStack {
            List {
                ForEach(pending) { transaction in
                    TransactionListRow(
                        transaction: transaction,
                        category: categories.first { $0.id == transaction.categoryID },
                        showsDate: true
                    ) {
                        editorTarget = .existing(transaction)
                    }
                }
            }
            .overlay {
                if pending.isEmpty {
                    ContentUnavailableView(
                        "没有待补全的账目",
                        systemImage: "checkmark.circle",
                        description: Text("只记了金额、还没选分类的账目会出现在这里")
                    )
                }
            }
            .navigationTitle("待补全")
            .sheet(item: $editorTarget) { target in
                TransactionEditorView(transaction: target.transaction)
            }
        }
    }
}
