import SwiftData
import SwiftUI

@main
struct AutoBillApp: App {
    init() {
        BackupService.removeOldExports()
        // 必须在启动完成前设置，否则冷启动时收不到通知点击。
        NotificationManager.shared.activate()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch AppDatabase.shared {
                case .success(let container):
                    RootView()
                        .modelContainer(container)
                case .failure(let error):
                    ContentUnavailableView(
                        "无法打开数据库",
                        systemImage: "exclamationmark.triangle",
                        description: Text("数据没有被删除。请不要卸载 App，先重启设备再试。\n\(error.localizedDescription)")
                    )
                }
            }
            .environment(\.locale, Locale(identifier: "zh_Hans_CN"))
        }
    }
}
