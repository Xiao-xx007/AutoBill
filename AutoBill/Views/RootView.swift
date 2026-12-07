import SwiftData
import SwiftUI

struct RootView: View {
    @Query(filter: #Predicate<BillTransaction> { $0.statusRaw == "pending" })
    private var pending: [BillTransaction]

    var body: some View {
        TabView {
            LedgerView()
                .tabItem { Label("账目", systemImage: "list.bullet") }
            InboxView()
                .tabItem { Label("待补全", systemImage: "tray") }
                .badge(pending.count)
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape") }
        }
    }
}
