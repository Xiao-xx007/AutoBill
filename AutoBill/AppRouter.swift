import Foundation
import Observation

enum AppSection: String, CaseIterable, Identifiable {
    case ledger
    case inbox
    case stats
    case settings

    var id: AppSection { self }

    var title: String {
        switch self {
        case .ledger: return "账目"
        case .inbox: return "待补全"
        case .stats: return "统计"
        case .settings: return "设置"
        }
    }

    var icon: String {
        switch self {
        case .ledger: return "list.bullet"
        case .inbox: return "tray"
        case .stats: return "chart.pie"
        case .settings: return "gearshape"
        }
    }
}

/// 全局导航状态。通知点击和 deep link 都汇总到这里。
@MainActor
@Observable
final class AppRouter {
    static let shared = AppRouter()

    var section: AppSection? = .ledger
    var editorTarget: EditorTarget?
    /// 等待打开的账目。若正在编辑别的账目，等关闭后再打开，避免丢失草稿。
    var requestedTransactionID: UUID?

    /// 处理 autobill://pending/<id>，其他链接忽略。
    func open(_ url: URL) {
        guard let id = DeepLink.transactionID(from: url) else { return }
        requestedTransactionID = id
    }
}

enum DeepLink {
    static func pendingURL(id: UUID) -> URL? {
        URL(string: "autobill://pending/\(id.uuidString)")
    }

    static func transactionID(from url: URL) -> UUID? {
        guard url.scheme?.lowercased() == "autobill", url.host() == "pending" else { return nil }
        return UUID(uuidString: url.lastPathComponent)
    }
}
