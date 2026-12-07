import Foundation

/// 把账目导出为便于用 Excel 查看的 CSV。恢复数据请使用 JSON 备份。
public enum CSVExporter {
    public static let header = [
        "时间", "收/支", "金额(元)", "分类", "对方", "商品说明", "渠道", "来源", "状态", "备注", "订单号"
    ]

    public static func export(
        transactions: [TransactionRecord],
        categories: [CategoryRecord],
        timeZone: TimeZone
    ) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"

        var categoryNames: [String: String] = [:]
        for category in categories {
            categoryNames[category.id] = category.name
        }

        var rows = [header]
        for item in transactions {
            var categoryName = ""
            if let categoryID = item.categoryID {
                categoryName = categoryNames[categoryID] ?? ""
            }
            // 订单号末尾加制表符，避免 Excel 把长数字显示成科学计数法。
            var orderNo = ""
            if let value = item.orderNo, !value.isEmpty {
                orderNo = safeText(value) + "\t"
            }
            rows.append([
                formatter.string(from: item.date),
                item.direction.displayName,
                Money.plain(cents: item.amountCents),
                safeText(categoryName),
                safeText(item.counterparty),
                safeText(item.product),
                item.channel.displayName,
                item.source.displayName,
                item.status.displayName,
                safeText(item.note),
                orderNo
            ])
        }

        // 开头的 BOM 让 Excel 正确识别 UTF-8 中文。
        let body = rows.map { row in row.map(escape).joined(separator: ",") }.joined(separator: "\r\n")
        return "\u{FEFF}" + body + "\r\n"
    }

    /// 防止商户名等外部文本被 Excel 当作公式执行。
    private static func safeText(_ text: String) -> String {
        guard let first = text.unicodeScalars.first else { return text }
        let risky: [Unicode.Scalar] = ["=", "+", "-", "@", "\t", "\r"]
        return risky.contains(first) ? "'" + text : text
    }

    private static func escape(_ field: String) -> String {
        // "\r\n" 在 Swift 里是一个 Character，所以按 unicodeScalars 检查。
        let special: [Unicode.Scalar] = [",", "\"", "\n", "\r"]
        guard field.unicodeScalars.contains(where: { special.contains($0) }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
