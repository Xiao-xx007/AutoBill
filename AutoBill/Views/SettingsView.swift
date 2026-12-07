import AutoBillCore
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import UserNotifications

enum SettingsKeys {
    /// 是否保存 OCR 原文，默认关闭。
    static let savesRawText = "savesRawText"
}

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    @AppStorage(SettingsKeys.savesRawText) private var savesRawText = false

    @State private var notificationStatus: UNAuthorizationStatus?
    @State private var exportedFile: ExportedFile?
    @State private var isImporting = false
    @State private var pendingRestore: BackupDocument?
    @State private var resultMessage: String?
    @State private var resultIsError = false

    var body: some View {
        NavigationStack {
            Form {
                notificationSection
                privacySection
                backupSection
                Section("关于") {
                    LabeledContent("版本", value: appVersion)
                }
            }
            .navigationTitle("设置")
            .task(id: scenePhase) { await refreshNotificationStatus() }
            .sheet(item: $exportedFile) { file in
                ActivityView(url: file.url)
                    .presentationDetents([.medium, .large])
            }
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
                readBackup(result)
            }
            .alert("恢复备份？", isPresented: isConfirmingRestore, presenting: pendingRestore) { document in
                Button("恢复") { restore(document) }
                Button("取消", role: .cancel) {}
            } message: { document in
                Text("备份中有 \(document.transactions.count) 笔账目。同一笔账目以备份为准，本机多出来的账目会保留。")
            }
        }
    }

    // MARK: - 分区

    private var notificationSection: some View {
        Section {
            LabeledContent("通知权限", value: notificationStatusText)
            if notificationStatus == .notDetermined {
                Button("开启通知") {
                    Task {
                        _ = try? await UNUserNotificationCenter.current()
                            .requestAuthorization(options: [.alert, .sound, .badge])
                        await refreshNotificationStatus()
                    }
                }
            } else if notificationStatus == .denied {
                Button("去系统设置开启") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        openURL(url)
                    }
                }
            }
        } header: {
            Text("通知")
        } footer: {
            Text("截图识别到账单后，会用本地通知提醒你补全。")
        }
    }

    private var privacySection: some View {
        Section {
            Toggle("保存识别原文", isOn: $savesRawText)
        } header: {
            Text("隐私")
        } footer: {
            Text("默认关闭。开启后，截图中识别出的全部文字会随账目保存在本机，也会包含在 JSON 备份里。截图本身不会保存。")
        }
    }

    private var backupSection: some View {
        Section {
            Button("导出 JSON 备份") { export(BackupService.writeJSON) }
            Button("导出 CSV 表格") { export(BackupService.writeCSV) }
            Button("从 JSON 恢复") { isImporting = true }
            if let resultMessage {
                Text(resultMessage)
                    .foregroundStyle(resultIsError ? Color.red : Color.secondary)
            }
        } header: {
            Text("数据备份")
        } footer: {
            Text("数据只存在这台设备上，删除 App 会一并删除。请定期导出 JSON 备份；CSV 仅供查看，不能用来恢复。")
        }
    }

    // MARK: - 逻辑

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-"
    }

    private var notificationStatusText: String {
        switch notificationStatus {
        case .none: return "…"
        case .some(.notDetermined): return "未设置"
        case .some(.denied): return "已关闭"
        default: return "已开启"
        }
    }

    private var isConfirmingRestore: Binding<Bool> {
        Binding(get: { pendingRestore != nil }, set: { if !$0 { pendingRestore = nil } })
    }

    private func refreshNotificationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationStatus = settings.authorizationStatus
    }

    private func export(_ write: (ModelContext) throws -> URL) {
        do {
            resultMessage = nil
            exportedFile = ExportedFile(url: try write(context))
        } catch {
            show(error)
        }
    }

    private func readBackup(_ result: Result<URL, Error>) {
        do {
            resultMessage = nil
            let url = try result.get()
            let isScoped = url.startAccessingSecurityScopedResource()
            defer {
                if isScoped { url.stopAccessingSecurityScopedResource() }
            }
            pendingRestore = try BackupCodec.decode(Data(contentsOf: url))
        } catch {
            show(error)
        }
    }

    private func restore(_ document: BackupDocument) {
        do {
            let summary = try BackupService.restore(document, into: context)
            resultIsError = false
            resultMessage = "恢复完成：新增 \(summary.added) 笔，覆盖 \(summary.updated) 笔。"
        } catch {
            show(error)
        }
    }

    private func show(_ error: Error) {
        resultIsError = true
        resultMessage = "操作失败：" + error.localizedDescription
    }
}

private struct ExportedFile: Identifiable {
    let url: URL
    var id: URL { url }
}

/// 系统分享面板。
private struct ActivityView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
