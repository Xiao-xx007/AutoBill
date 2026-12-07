import SwiftData
import SwiftUI

/// iPhone 用底部标签栏，iPad 等宽屏用侧边栏。
struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Query(filter: #Predicate<BillTransaction> { $0.statusRaw == "pending" })
    private var pending: [BillTransaction]

    @State private var router = AppRouter.shared
    @State private var columnVisibility = NavigationSplitViewVisibility.all

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                splitLayout
            } else {
                tabLayout
            }
        }
        .environment(router)
        .sheet(item: $router.editorTarget, onDismiss: openRequestedTransaction) { target in
            TransactionEditorView(transaction: target.transaction)
        }
        .onOpenURL { router.open($0) }
        .onChange(of: router.requestedTransactionID, initial: true) {
            openRequestedTransaction()
        }
        .task {
            await NotificationManager.shared.requestPermissionIfNeeded()
            #if DEBUG
            await SampleData.sendNotificationIfRequested()
            #endif
        }
    }

    private var tabLayout: some View {
        TabView(selection: $router.section) {
            ForEach(AppSection.allCases) { section in
                content(section)
                    .tabItem { Label(section.title, systemImage: section.icon) }
                    .badge(section == .inbox ? pending.count : 0)
                    .tag(Optional(section))
            }
        }
    }

    private var splitLayout: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            List(AppSection.allCases, selection: $router.section) { section in
                Label(section.title, systemImage: section.icon)
                    .badge(section == .inbox ? pending.count : 0)
            }
            .navigationTitle("AutoBill")
            .navigationSplitViewColumnWidth(220)
        } detail: {
            content(router.section ?? .ledger)
        }
        .navigationSplitViewStyle(.balanced)
    }

    @ViewBuilder
    private func content(_ section: AppSection) -> some View {
        switch section {
        case .ledger: LedgerView()
        case .inbox: InboxView()
        case .stats: StatsView()
        case .settings: SettingsView()
        }
    }

    private func openRequestedTransaction() {
        guard router.editorTarget == nil, let id = router.requestedTransactionID else { return }
        router.requestedTransactionID = nil
        router.section = .inbox
        let descriptor = FetchDescriptor<BillTransaction>(predicate: #Predicate { $0.id == id })
        if let transaction = try? context.fetch(descriptor).first {
            router.editorTarget = .existing(transaction)
        }
    }
}
