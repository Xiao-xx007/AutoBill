import Foundation

/// 金额处理。全程使用整数「分」，不经过浮点数。
public enum Money {
    /// 单笔上限 100 亿元，既能拦住误输入，也保证求和不会溢出。
    public static let maxTransactionCents = 1_000_000_000_000

    public static func isValidTransactionAmount(_ cents: Int) -> Bool {
        cents > 0 && cents <= maxTransactionCents
    }

    /// 不带千分位的文本，用于输入框和 CSV，例如 123456 -> "1234.56"。
    public static func plain(cents: Int) -> String {
        format(cents: cents).replacingOccurrences(of: ",", with: "")
    }

    /// 把金额文本解析为分，例如 "¥1,234.5" -> 123450、"-12.30" -> -1230。
    /// 格式不合法（多于两位小数、千分位错误、溢出等）时返回 nil。
    public static func parseCents(_ text: String) -> Int? {
        var body = text.filter { !$0.isWhitespace && $0 != "¥" && $0 != "￥" }
        body = body.replacingOccurrences(of: "，", with: ",")

        var isNegative = false
        if let first = body.first, first == "-" || first == "+" {
            isNegative = first == "-"
            body.removeFirst()
        }

        let parts = body.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 1 || parts.count == 2 else { return nil }
        guard let yuan = parseYuan(parts[0]) else { return nil }

        var fen = 0
        if parts.count == 2 {
            let fraction = parts[1]
            guard (1...2).contains(fraction.count), isDigits(fraction) else { return nil }
            let padded = fraction.count == 1 ? fraction + "0" : fraction
            guard let value = Int(padded) else { return nil }
            fen = value
        }

        let (scaled, scaleOverflow) = yuan.multipliedReportingOverflow(by: 100)
        guard !scaleOverflow else { return nil }
        let (total, addOverflow) = scaled.addingReportingOverflow(fen)
        guard !addOverflow else { return nil }
        return isNegative ? -total : total
    }

    /// 把分格式化为带千分位、两位小数的文本（不含货币符号），例如 123456 -> "1,234.56"。
    public static func format(cents: Int) -> String {
        let magnitude = cents.magnitude
        let yuanDigits = Array(String(magnitude / 100))
        let fen = magnitude % 100

        var grouped = ""
        for (index, digit) in yuanDigits.enumerated() {
            if index > 0 && (yuanDigits.count - index) % 3 == 0 {
                grouped.append(",")
            }
            grouped.append(digit)
        }

        let sign = cents < 0 ? "-" : ""
        let fenText = fen < 10 ? "0\(fen)" : "\(fen)"
        return "\(sign)\(grouped).\(fenText)"
    }

    /// 解析元的整数部分；有逗号时必须是合法的千分位分组。
    private static func parseYuan(_ text: String) -> Int? {
        let groups = text.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
        guard groups.allSatisfy(isDigits) else { return nil }
        if groups.count > 1 {
            guard groups[0].count <= 3, groups.dropFirst().allSatisfy({ $0.count == 3 }) else {
                return nil
            }
        }
        return Int(groups.joined())
    }

    private static func isDigits(_ text: String) -> Bool {
        !text.isEmpty && text.allSatisfy { $0 >= "0" && $0 <= "9" && $0.isASCII }
    }
}
