import Foundation

/// 一行识别出的文字。坐标归一化到 0...1，原点在左上角。
public struct OCRLine: Equatable, Sendable {
    public var text: String
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(text: String, x: Double, y: Double, width: Double, height: Double) {
        self.text = text
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    var midY: Double { y + height / 2 }
}

/// 解析器的输入。calendar 应为公历。
public struct BillInput: Sendable {
    public var lines: [OCRLine]
    public var now: Date
    public var calendar: Calendar

    public init(lines: [OCRLine], now: Date, calendar: Calendar) {
        self.lines = lines
        self.now = now
        self.calendar = calendar
    }

    /// 没有位置信息的纯文本（例如以后的银行短信），按行从上到下排列。
    public init(text: String, now: Date, calendar: Calendar) {
        let parts = text.split(whereSeparator: \.isNewline).map(String.init)
        let lines = parts.enumerated().map { index, part in
            OCRLine(text: part, x: 0, y: Double(index) * 0.02, width: 1, height: 0.01)
        }
        self.init(lines: lines, now: now, calendar: calendar)
    }
}

public enum BillLayout: String, Sendable {
    case wechatSuccess
    case wechatDetail
    case alipaySuccess
    case alipayDetail
}

public struct ParsedBill: Equatable, Sendable {
    public var amountCents: Int
    public var direction: TransactionDirection
    public var counterparty: String
    public var product: String
    /// 页面上没有时间时为 nil，由调用方改用当前时间。
    public var date: Date?
    public var channel: TransactionChannel
    /// 例如「零钱」「花呗」。
    public var paymentMethod: String?
    public var orderNo: String?
    public var layout: BillLayout?
    /// 0...1，越大越可信。
    public var confidence: Double
}

/// 可插拔的解析规则。以后的银行短信规则实现这个协议即可。
public protocol BillTextParser {
    /// 不是账单时返回 nil。
    func parse(_ input: BillInput) -> ParsedBill?
}

public struct BillParser {
    private let parsers: [BillTextParser]

    public init(parsers: [BillTextParser] = [PaymentPageParser()]) {
        self.parsers = parsers
    }

    /// 返回最可信的结果；都不认识则为 nil。
    public func parse(_ input: BillInput) -> ParsedBill? {
        parsers.compactMap { $0.parse(input) }.max { $0.confidence < $1.confidence }
    }
}

public enum ScreenshotDuplicate {
    /// 判断新识别的账目是否已经记过（例如在同一页面连按了两次）。
    public static func matches(existing: TransactionRecord, new: TransactionRecord) -> Bool {
        guard existing.amountCents == new.amountCents,
              existing.direction == new.direction,
              existing.channel == new.channel else { return false }
        if let oldNo = existing.orderNo, let newNo = new.orderNo, !oldNo.isEmpty, !newNo.isEmpty {
            return oldNo == newNo
        }
        return existing.source == .screenshot
            && existing.counterparty == new.counterparty
            && abs(existing.date.timeIntervalSince(new.date)) <= 60
    }
}

// MARK: - 文本工具

enum TextTools {
    /// 全角字符转半角。逐字符一一对应，长度不变。
    static func normalize(_ text: String) -> String {
        var result = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0xFF01...0xFF5E:
                result.append(Unicode.Scalar(scalar.value - 0xFEE0) ?? scalar)
            case 0xFFE5:
                result.append("¥")
            case 0x2212, 0x2013, 0x2014:
                result.append("-")
            case 0x3000:
                result.append(" ")
            default:
                result.append(scalar)
            }
        }
        return String(result)
    }

    /// 转半角并去掉全部空白，用于关键词匹配。
    static func compact(_ text: String) -> String {
        normalize(text).filter { !$0.isWhitespace }
    }

    /// 返回第一个匹配的各个分组；没参与匹配的分组为空字符串。
    static func firstMatch(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let source = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: source.length)) else {
            return nil
        }
        return (0..<match.numberOfRanges).map { index in
            let range = match.range(at: index)
            return range.location == NSNotFound ? "" : source.substring(with: range)
        }
    }
}

enum BillDateParser {
    /// 支持「2026年12月2日 16:54:03」「2026-12-02 16:54」「2026/12/2 16:54」和不带年份的「12月2日 16:54」。
    static func parse(_ text: String, now: Date, calendar: Calendar) -> Date? {
        let normalized = TextTools.normalize(text)
        let time = #"\s*(\d{1,2}):(\d{2})(?::(\d{2}))?"#

        if let groups = TextTools.firstMatch(
            #"(20\d{2})\s*[年\-/.]\s*(\d{1,2})\s*[月\-/.]\s*(\d{1,2})\s*日?"# + time, in: normalized
        ) {
            return makeDate(groups.dropFirst().map { Int($0) ?? 0 }, now: now, calendar: calendar)
        }
        if let groups = TextTools.firstMatch(#"(\d{1,2})月(\d{1,2})日"# + time, in: normalized) {
            let values = groups.dropFirst().map { Int($0) ?? 0 }
            let year = calendar.component(.year, from: now)
            return makeDate([year] + values, now: now, calendar: calendar)
                ?? makeDate([year - 1] + values, now: now, calendar: calendar)
        }
        return nil
    }

    /// 日期不存在或在未来（允许一天误差）时返回 nil。
    private static func makeDate(_ values: [Int], now: Date, calendar: Calendar) -> Date? {
        guard values.count == 6 else { return nil }
        let components = DateComponents(
            year: values[0], month: values[1], day: values[2],
            hour: values[3], minute: values[4], second: values[5]
        )
        guard (1...12).contains(values[1]), (1...31).contains(values[2]),
              values[3] < 24, values[4] < 60, values[5] < 60,
              let date = calendar.date(from: components),
              calendar.component(.day, from: date) == values[2],
              date <= now.addingTimeInterval(86_400) else { return nil }
        return date
    }
}
