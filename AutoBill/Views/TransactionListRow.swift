import AutoBillCore
import SwiftData
import SwiftUI

/// 账目行：点击打开编辑页，左滑删除（需确认）。
struct TransactionListRow: View {
    @Environment(\.modelContext) private var context

    let transaction: BillTransaction
    let category: BillCategory?
    var showsDate = false
    let onOpen: () -> Void

    @State private var isConfirmingDelete = false

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 12) {
                Image(systemName: category?.icon ?? "questionmark.circle")
                    .font(.title3)
                    .foregroundStyle(.tint)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        Text(transaction.date, format: dateFormat)
                        Text(transaction.channel.displayName)
                        if transaction.status == .pending {
                            Text("待补全")
                                .foregroundStyle(.orange)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer()
                Text(amountText)
                    .monospacedDigit()
                    .foregroundStyle(transaction.direction == .income ? Color.green : Color.primary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing) {
            Button("删除") { isConfirmingDelete = true }
                .tint(.red)
        }
        .confirmationDialog("删除这笔账目？", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("删除", role: .destructive, action: delete)
        } message: {
            Text("删除后无法恢复。")
        }
    }

    private var title: String {
        if !transaction.counterparty.isEmpty { return transaction.counterparty }
        if !transaction.product.isEmpty { return transaction.product }
        return category?.name ?? "未填写"
    }

    private var amountText: String {
        let sign = transaction.direction == .income ? "+" : "-"
        return sign + Money.format(cents: transaction.amountCents)
    }

    private var dateFormat: Date.FormatStyle {
        showsDate
            ? .dateTime.month().day().hour().minute()
            : .dateTime.hour().minute()
    }

    private func delete() {
        context.delete(transaction)
        // 保存失败会回滚，账目会重新出现在列表里。
        try? context.saveOrRollback()
    }
}
