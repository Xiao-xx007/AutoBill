import AppIntents
import SwiftData

/// 快捷指令动作：接收任意来源的一张图片。识别到账单只发通知，不打开 App；不是账单则静默结束。
struct RecordScreenshotBillIntent: AppIntent {
    static var title: LocalizedStringResource = "AutoBill 识别账单"
    static var description = IntentDescription("识别支付截图并存入待补全。全程在本机处理，图片不会保存。")
    static var openAppWhenRun = false

    // 最低支持 iOS 17，所以用类型标识符；"public.image" 等同于 UTType.image。
    @Parameter(
        title: "图片",
        supportedTypeIdentifiers: ["public.image"],
        inputConnectionBehavior: .connectToPreviousIntentResult
    )
    var image: IntentFile

    static var parameterSummary: some ParameterSummary {
        Summary("识别 \(\.$image) 中的账单")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let container = try AppDatabase.shared.get()
        try await BillRecorder.record(imageData: image.data, into: container.mainContext)
        return .result()
    }
}

struct AutoBillShortcuts: AppShortcutsProvider {
    // 名称故意与用户自建的「AutoBill 识别账单」快捷指令不同，避免在操作按钮设置里选错。
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RecordScreenshotBillIntent(),
            phrases: ["用\(.applicationName)识别图片"],
            shortTitle: "选图片识别",
            systemImageName: "doc.text.viewfinder"
        )
    }
}
