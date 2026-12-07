import AutoBillCore
import SwiftData
import SwiftUI

enum EditorTarget: Identifiable {
    case new
    case existing(BillTransaction)

    var id: String {
        switch self {
        case .new: return "new"
        case .existing(let transaction): return transaction.id.uuidString
        }
    }

    var transaction: BillTransaction? {
        switch self {
        case .new: return nil
        case .existing(let transaction): return transaction
        }
    }
}

/// 新增、编辑、补全共用的页面。编辑的是草稿，点保存才写入数据库。
struct TransactionEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \BillCategory.sortOrder) private var categories: [BillCategory]

    private let transaction: BillTransaction?
    private let isPending: Bool

    @State private var amountText: String
    @State private var draft: TransactionRecord
    @State private var isConfirmingDelete = false
    @State private var errorMessage: String?
    @FocusState private var isEditing: Bool

    init(transaction: BillTransaction?) {
        self.transaction = transaction
        if let transaction {
            isPending = transaction.status == .pending
            _draft = State(initialValue: transaction.record)
            _amountText = State(initialValue: Money.plain(cents: transaction.amountCents))
        } else {
            isPending = false
            // 默认渠道用微信，之后导入微信账单时才能按渠道匹配去重。
            _draft = State(initialValue: TransactionRecord(
                date: Date(),
                amountCents: 0,
                direction: .expense,
                channel: .wechat,
                source: .manual,
                status: .confirmed
            ))
            _amountText = State(initialValue: "")
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                amountSection
                categorySection
                detailSection
                actionSection
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isPending ? "确认入账" : "保存") { save(as: .confirmed) }
                        .disabled(validAmount == nil || draft.categoryID == nil)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("收起键盘") { isEditing = false }
                }
            }
            .alert("操作失败", isPresented: hasError) {
                Button("好") {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    // MARK: - 分区

    private var amountSection: some View {
        Section {
            Picker("收支", selection: $draft.direction) {
                ForEach(TransactionDirection.allCases, id: \.self) { direction in
                    Text(direction.displayName).tag(direction)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: draft.direction) {
                // 收入与支出的分类不同，切换后需要重选。
                draft.categoryID = nil
            }
            HStack {
                Text("¥")
                TextField("0.00", text: $amountText)
                    .keyboardType(.decimalPad)
                    .focused($isEditing)
                    .accessibilityIdentifier("amountField")
            }
            .font(.title.monospacedDigit())
        } footer: {
            if !amountText.isEmpty && validAmount == nil {
                Text("请输入大于 0 的金额，最多两位小数")
                    .foregroundStyle(.red)
            }
        }
    }

    private var categorySection: some View {
        Section("分类") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 64))], spacing: 12) {
                ForEach(categories.filter { $0.direction == draft.direction }) { category in
                    CategoryButton(
                        category: category,
                        isSelected: draft.categoryID == category.id
                    ) {
                        draft.categoryID = category.id
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var detailSection: some View {
        Section("详情") {
            TextField("对方 / 商户", text: $draft.counterparty)
                .focused($isEditing)
            TextField("商品说明", text: $draft.product)
                .focused($isEditing)
            DatePicker("时间", selection: $draft.date)
            Picker("渠道", selection: $draft.channel) {
                ForEach(TransactionChannel.allCases, id: \.self) { channel in
                    Text(channel.displayName).tag(channel)
                }
            }
            TextField("备注", text: $draft.note, axis: .vertical)
                .focused($isEditing)
            if let orderNo = draft.orderNo, !orderNo.isEmpty {
                LabeledContent("订单号", value: orderNo)
            }
            if let rawText = draft.rawText, !rawText.isEmpty {
                DisclosureGroup("识别原文") {
                    Text(rawText)
                        .font(.caption)
                        .textSelection(.enabled)
                }
            }
        }
    }

    private var actionSection: some View {
        Section {
            if transaction == nil || isPending {
                Button("先存着，稍后补全") { save(as: .pending) }
                    .disabled(validAmount == nil)
            }
            if transaction != nil {
                Button("删除账目", role: .destructive) { isConfirmingDelete = true }
                    .confirmationDialog(
                        "删除这笔账目？",
                        isPresented: $isConfirmingDelete,
                        titleVisibility: .visible
                    ) {
                        Button("删除", role: .destructive, action: delete)
                    } message: {
                        Text("删除后无法恢复。")
                    }
            }
        }
    }

    // MARK: - 逻辑

    private var title: String {
        if transaction == nil { return "记一笔" }
        return isPending ? "补全账目" : "编辑账目"
    }

    private var validAmount: Int? {
        guard let cents = Money.parseCents(amountText), Money.isValidTransactionAmount(cents) else {
            return nil
        }
        return cents
    }

    private var hasError: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }

    private func save(as status: TransactionStatus) {
        guard let cents = validAmount else { return }
        var record = draft
        record.amountCents = cents
        record.status = status
        record.counterparty = record.counterparty.trimmingCharacters(in: .whitespacesAndNewlines)
        record.product = record.product.trimmingCharacters(in: .whitespacesAndNewlines)
        record.note = record.note.trimmingCharacters(in: .whitespacesAndNewlines)

        if let transaction {
            transaction.apply(record)
        } else {
            context.insert(BillTransaction(record: record))
        }
        finish()
    }

    private func delete() {
        guard let transaction else { return }
        context.delete(transaction)
        finish()
    }

    private func finish() {
        do {
            try context.saveOrRollback()
            // 已经处理过，通知中心里的提醒就不用留着了。
            NotificationManager.shared.removeDelivered(id: draft.id)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct CategoryButton: View {
    let category: BillCategory
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: category.icon)
                    .font(.title3)
                    .frame(width: 44, height: 44)
                    .background(isSelected ? Color.accentColor : Color.secondary.opacity(0.15), in: Circle())
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                Text(category.name)
                    .font(.caption)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(category.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
