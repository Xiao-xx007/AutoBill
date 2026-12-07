import Foundation

/// 识别微信、支付宝的支付成功页和账单详情页。只靠关键词与版式，不联网。
public struct PaymentPageParser: BillTextParser {
    public init() {}

    public func parse(_ input: BillInput) -> ParsedBill? {
        let page = Page(lines: input.lines)
        guard !page.hasFailureStatus,
              let status = page.status,
              let amount = page.amount else { return nil }

        // 金额前的正负号最可靠，其次才看关键词。
        let direction = amount.signedDirection ?? status
        let dateLabels = direction == .income
            ? ["收款时间", "到账时间", "退款时间", "转账时间", "支付时间", "交易时间", "创建时间"]
            : ["支付时间", "付款时间", "交易时间", "转账时间", "创建时间"]
        let date = page.date(labels: dateLabels, now: input.now, calendar: input.calendar)

        let channelScore = page.wechatScore - page.alipayScore
        let channel: TransactionChannel = channelScore >= 0 ? .wechat : .alipay
        let isDetail = page.fields.count >= 3
        let layout: BillLayout
        if channel == .wechat {
            layout = isDetail ? .wechatDetail : .wechatSuccess
        } else {
            layout = isDetail ? .alipayDetail : .alipaySuccess
        }

        var confidence = 0.5
        if channelScore != 0 { confidence += 0.2 }
        if date != nil { confidence += 0.15 }
        if amount.hasCurrency || amount.signedDirection != nil { confidence += 0.15 }

        let orderLabels = channel == .wechat ? ["交易单号", "转账单号"] : ["订单号", "交易号"]
        return ParsedBill(
            amountCents: amount.cents,
            direction: direction,
            counterparty: page.counterparty(direction: direction, amountRow: amount.rowIndex),
            product: page.value(["商品说明", "商品名称", "商品", "转账说明", "转账备注"]) ?? "",
            date: date,
            channel: channel,
            paymentMethod: page.value(["支付方式", "付款方式"]),
            orderNo: page.orderNo(labels: orderLabels),
            layout: layout,
            confidence: confidence
        )
    }
}

// MARK: - 关键词

private enum Words {
    static let failure = [
        "支付失败", "付款失败", "转账失败", "待支付", "待付款", "未支付", "等待付款",
        "支付已取消", "交易关闭"
    ]
    static let expense = [
        "支付成功", "付款成功", "已支付", "已付款", "转账成功", "交易成功", "已转账",
        "已收钱", "已全额退款", "已退款", "已部分退款"
    ]
    static let income = ["收款到账", "收款成功", "已存入零钱", "已到账", "退款成功", "已转入"]

    static let amountLabels = [
        "付款金额", "支付金额", "实付金额", "实付款", "实付", "收款金额", "转账金额", "退款金额", "金额"
    ]
    static let discount = ["优惠", "立减", "红包", "减免", "原价", "奖励", "积分", "券", "余额", "省"]

    /// 详情页左侧的字段名。长的在前，保证「商品说明」先于「商品」匹配。
    static let fieldLabels = [
        "当前状态", "支付时间", "付款时间", "交易时间", "转账时间", "收款时间", "到账时间", "退款时间", "创建时间",
        "商品说明", "商品名称", "商品", "商户全称", "收单机构", "清算机构", "支付方式", "付款方式", "收款方式", "退款方式",
        "交易单号", "转账单号", "商户单号", "商家订单号", "订单号", "交易号", "转账说明", "转账备注",
        "收款方备注", "付款方留言", "收款方", "收款人", "付款方", "付款人", "对方账户", "账单分类", "标签和备注", "标签", "备注",
        "计入收支", "账单服务", "联系商家"
    ].sorted { $0.count > $1.count }

    static let wechatMarkers = [
        "微信", "零钱", "财付通", "当前状态", "交易单号", "转账单号", "商户单号", "商户全称"
    ]
    static let alipayMarkers = [
        "支付宝", "花呗", "余额宝", "蚂蚁", "付款方式", "商家订单号", "创建时间", "账单分类", "计入收支", "商品说明"
    ]

    /// 不可能是商户名的界面文字。
    static let chrome: Set<String> = [
        "完成", "返回", "返回商家", "关闭", "账单", "全部账单", "账单详情", "交易详情", "详情", "更多", "客服",
        "微信支付", "支付宝", "支付", "微信", "中国移动", "中国联通", "中国电信", "中国广电", "5G", "5GA", "4G", "LTE", "WiFi", "Wi-Fi"
    ]
}

// MARK: - 页面

private struct Row {
    var lines: [OCRLine]

    var joined: String { lines.map(\.text).joined(separator: " ") }
}

private struct Field {
    let label: String
    let value: String
    let rowIndex: Int
}

private struct Amount {
    let cents: Int
    let signedDirection: TransactionDirection?
    let hasCurrency: Bool
    let isLabeled: Bool
    let height: Double
    let rowIndex: Int
}

private struct Page {
    let rows: [Row]
    let fields: [Field]
    private let compactLines: [String]

    init(lines: [OCRLine]) {
        let usable = lines.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        let rows = Page.makeRows(usable)
        self.rows = rows
        self.fields = Page.makeFields(rows)
        self.compactLines = usable.map { TextTools.compact($0.text) }
    }

    /// 把高度相近的文字归为同一行，行内从左到右。
    private static func makeRows(_ lines: [OCRLine]) -> [Row] {
        var rows: [Row] = []
        for line in lines.sorted(by: { $0.midY < $1.midY }) {
            if let anchor = rows.last?.lines.first,
               line.midY - anchor.midY < 0.5 * max(line.height, anchor.height) {
                rows[rows.count - 1].lines.append(line)
            } else {
                rows.append(Row(lines: [line]))
            }
        }
        for index in rows.indices {
            rows[index].lines.sort { $0.x < $1.x }
        }
        return rows
    }

    // MARK: 字段

    /// 拆出行首的字段名；不是字段则返回 nil。
    private static func splitLabel(_ text: String) -> (label: String, rest: String)? {
        let original = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = TextTools.normalize(original)
        for label in Words.fieldLabels where normalized.hasPrefix(label) {
            let rest = normalized.dropFirst(label.count)
            // 短字段名容易误伤商户名（如「商品街小店」），要求后面有分隔。
            if label.count < 4, let next = rest.first, !next.isWhitespace, next != ":" {
                return nil
            }
            let separators = CharacterSet.whitespaces.union(CharacterSet(charactersIn: ":："))
            let value = String(original.dropFirst(label.count)).trimmingCharacters(in: separators)
            return (label, value)
        }
        return nil
    }

    private static func hasLabel(_ row: Row) -> Bool {
        row.lines.contains { splitLabel($0.text) != nil }
    }

    private static func makeFields(_ rows: [Row]) -> [Field] {
        var fields: [Field] = []
        for (rowIndex, row) in rows.enumerated() {
            for (lineIndex, line) in row.lines.enumerated() {
                guard let (label, rest) = splitLabel(line.text) else { continue }
                var parts = rest.isEmpty ? [] : [rest]
                for other in row.lines.dropFirst(lineIndex + 1) {
                    if splitLabel(other.text) != nil { break }
                    parts.append(other.text.trimmingCharacters(in: .whitespaces))
                }
                // 值可能在下一行（纯文本，或名称与值上下排列）。
                if parts.isEmpty, rowIndex + 1 < rows.count {
                    let next = rows[rowIndex + 1]
                    if !hasLabel(next), !Words.chrome.contains(TextTools.compact(next.joined)) {
                        parts.append(next.joined)
                    }
                }
                var value = parts.joined(separator: " ")
                if label.hasSuffix("号") {
                    value = joinWrappedNumber(value, after: rowIndex, rows: rows)
                }
                fields.append(Field(label: label, value: value, rowIndex: rowIndex))
            }
        }
        return fields
    }

    /// 长单号可能折成两行，把紧接着的纯字母数字行拼回来。
    private static func joinWrappedNumber(_ first: String, after rowIndex: Int, rows: [Row]) -> String {
        let value = TextTools.compact(first)
        guard value.count >= 10, value.count < 28, rowIndex + 1 < rows.count else { return value }
        let next = TextTools.compact(rows[rowIndex + 1].joined)
        guard next != value, next.count >= 2, isAlphanumeric(next) else { return value }
        return value + next
    }

    private static func isAlphanumeric(_ text: String) -> Bool {
        !text.isEmpty && text.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }

    func value(_ labels: [String]) -> String? {
        for label in labels {
            if let field = fields.first(where: { $0.label == label && !$0.value.isEmpty }) {
                return field.value
            }
        }
        return nil
    }

    func orderNo(labels: [String]) -> String? {
        guard let value = value(labels), value.count >= 10, Page.isAlphanumeric(value) else { return nil }
        return value
    }

    // MARK: 状态与渠道

    /// 状态文字都很短；长句子多半是聊天或广告。
    private var shortLines: [String] { compactLines.filter { $0.count <= 16 } }

    var hasFailureStatus: Bool {
        shortLines.contains { line in
            line == "支付中" || Words.failure.contains { line.contains($0) }
        }
    }

    /// 由关键词判断收支；没有支付或收款类关键词时为 nil。
    var status: TransactionDirection? {
        var isIncome = false
        var isExpense = false
        for line in shortLines {
            if let direction = Page.receiptDirection(line) {
                if direction == .income { isIncome = true } else { isExpense = true }
                continue
            }
            if Words.expense.contains(where: { line.contains($0) }) { isExpense = true }
            if Words.income.contains(where: { line.contains($0) }) { isIncome = true }
            // 转入零钱通、余额宝是自己账户间的划转，不算收入。
            if line.hasPrefix("转入"), !line.contains("零钱通"), !line.contains("余额宝") { isIncome = true }
        }
        if isExpense { return .expense }
        return isIncome ? .income : nil
    }

    /// 转账页：「你已收款」是收入，「小明已收款」「待小明确认收款」说明是我付的。
    private static func receiptDirection(_ line: String) -> TransactionDirection? {
        if line.hasPrefix("已收款") || line.hasPrefix("你已收款") { return .income }
        if line.hasSuffix("已收款") { return .expense }
        if line.hasPrefix("待"), line.hasSuffix("收款"), !line.hasPrefix("待你") { return .expense }
        return nil
    }

    var wechatScore: Int { score(Words.wechatMarkers) }
    var alipayScore: Int { score(Words.alipayMarkers) }

    private func score(_ markers: [String]) -> Int {
        markers.filter { marker in compactLines.contains { $0.contains(marker) } }.count
    }

    // MARK: 金额

    private static let amountPattern: String = {
        let prefixes = (Words.amountLabels + ["支付成功", "付款成功", "已支付", "已付款", "已收款"])
            .joined(separator: "|")
        // OCR 可能把负号认成「一」，把 ¥ 认成 Y。
        return "^(?:(" + prefixes + "):?)?([-+一])?([¥Y])?([-+])?"
            + #"(\d{1,3}(?:,\d{3})+|\d+)(\.\d{1,2})?(元)?$"#
    }()

    /// 主金额：优先字号最大的；字号接近时优先带「实付」等名称的，再取最靠上的。
    var amount: Amount? {
        var candidates: [Amount] = []
        for (rowIndex, row) in rows.enumerated() {
            let rowText = TextTools.compact(row.joined)
            if Page.hasLabel(row) || Words.discount.contains(where: { rowText.contains($0) }) { continue }
            for line in row.lines {
                if let candidate = Page.parseAmount(line, row: row, rowIndex: rowIndex) {
                    candidates.append(candidate)
                }
            }
        }
        guard let tallest = candidates.map(\.height).max() else { return nil }
        let main = candidates.filter { $0.height >= tallest * 0.8 }
        return main.first { $0.isLabeled } ?? main.first { $0.hasCurrency || $0.signedDirection != nil } ?? main.first
    }

    private static func parseAmount(_ line: OCRLine, row: Row, rowIndex: Int) -> Amount? {
        guard let groups = TextTools.firstMatch(amountPattern, in: TextTools.compact(line.text)) else { return nil }
        let others = row.lines.filter { $0 != line }.map { TextTools.compact($0.text) }
        let hasCurrency = !groups[3].isEmpty || !groups[7].isEmpty || others.contains { $0 == "¥" || $0 == "Y" }
        // 没有货币符号的整数可能是电量、序号等，不当作金额。
        guard hasCurrency || groups[6].count == 3 else { return nil }
        guard let cents = Money.parseCents(groups[5] + groups[6]), Money.isValidTransactionAmount(cents) else {
            return nil
        }
        let sign = groups[2].isEmpty ? groups[4] : groups[2]
        let direction: TransactionDirection?
        switch sign {
        case "": direction = nil
        case "+": direction = .income
        default: direction = .expense
        }
        return Amount(
            cents: cents,
            signedDirection: direction,
            hasCurrency: hasCurrency,
            isLabeled: !groups[1].isEmpty || others.contains { Words.amountLabels.contains($0) },
            height: line.height,
            rowIndex: rowIndex
        )
    }

    // MARK: 时间

    func date(labels: [String], now: Date, calendar: Calendar) -> Date? {
        for label in labels {
            for field in fields where field.label == label {
                if let date = BillDateParser.parse(field.value, now: now, calendar: calendar) { return date }
            }
        }
        for row in rows {
            if let date = BillDateParser.parse(row.joined, now: now, calendar: calendar) { return date }
        }
        return nil
    }

    // MARK: 对方

    func counterparty(direction: TransactionDirection, amountRow: Int) -> String {
        let labels = direction == .expense ? ["收款方", "收款人"] : ["付款方", "付款人"]
        if let name = value(labels) { return Page.cleanName(name) }

        // 微信把名称放在金额上方；向上遇到状态文字就停。
        for index in stride(from: amountRow - 1, through: 0, by: -1) {
            let text = rows[index].joined
            let line = TextTools.compact(text)
            if let name = Page.transferName(line) { return name }
            if isStatusText(line) { break }
            if isPossibleName(index) { return Page.cleanName(text) }
        }
        // 转账页的「待某某确认收款」也可能在别处。
        for line in compactLines {
            if let name = Page.transferName(line) { return name }
        }
        if let name = value(["对方账户", "商户全称"]) { return Page.cleanName(name) }
        // 支付宝成功页把名称放在金额下方。
        if amountRow + 1 < rows.count, isPossibleName(amountRow + 1),
           !isStatusText(TextTools.compact(rows[amountRow + 1].joined)) {
            return Page.cleanName(rows[amountRow + 1].joined)
        }
        return ""
    }

    private func isStatusText(_ line: String) -> Bool {
        guard line.count <= 16 else { return false }
        return Page.receiptDirection(line) != nil
            || (Words.expense + Words.income).contains { line.contains($0) }
    }

    private func isPossibleName(_ index: Int) -> Bool {
        let row = rows[index]
        let line = TextTools.compact(row.joined)
        if line.count < 2 || line.count > 40 || Page.hasLabel(row) { return false }
        if Words.chrome.contains(line) || Words.amountLabels.contains(line) { return false }
        if line.contains("¥") || ["优惠", "立减", "原价"].contains(where: { line.hasPrefix($0) }) { return false }
        // 状态栏时间、电量等没有字母或汉字，或以时间开头。
        if TextTools.firstMatch(#"^\d{1,2}:\d{2}"#, in: line) != nil { return false }
        return line.contains { $0.isLetter }
    }

    /// 从「待小明确认收款」「小明已收款」中取出名字。
    private static func transferName(_ line: String) -> String? {
        guard line.count <= 24, receiptDirection(line) == .expense,
              let groups = TextTools.firstMatch(#"^(?:待(.+?)(?:确认)?收款|(.+)已收款)$"#, in: line) else { return nil }
        let name = groups[1].isEmpty ? groups[2] : groups[1]
        return ["对方", "朋友"].contains(name) ? nil : name
    }

    /// 去掉「转账-给」「微信红包-来自」等前缀和末尾的箭头。
    private static func cleanName(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: CharacterSet(charactersIn: " <>〈〉《》›‹\t"))
        let pattern = #"^(?:扫二维码付款|二维码收款|微信转账|微信红包|转账|付款)\s*[-—–－]?\s*(?:转给|给|来自)\s*(.+)$"#
        if let groups = TextTools.firstMatch(pattern, in: trimmed) { return groups[1] }
        return trimmed
    }
}
