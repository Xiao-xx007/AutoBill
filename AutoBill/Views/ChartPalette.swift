import SwiftUI
import UIKit

/// 图表配色。前八色按固定顺序使用，相邻颜色对色弱也可区分；颜色跟随分类，不随金额排名变化。
enum ChartPalette {
    static let expense = series[0]
    static let income = series[1]

    private static let series: [Color] = [
        adaptive(0x257DE0, 0x338CED), adaptive(0xF47230, 0xE76624),
        adaptive(0x00B894, 0x00A888), adaptive(0xF2A600, 0xD28E05),
        adaptive(0xEE7FAC, 0xE24D8B), adaptive(0x008A17, 0x0AAC23),
        adaptive(0x6A4CE2, 0x9887EF), adaptive(0xEC4647, 0xEB6263)
    ]

    /// 颜色只有八种，占比通常较小的分类用灰阶，靠图标和名称区分。
    private static let categoryColors: [String: Color] = [
        "expense.food": series[0],
        "expense.transport": series[1],
        "expense.shopping": series[2],
        "expense.daily": series[3],
        "expense.entertainment": series[4],
        "expense.telecom": adaptive(0x8E8E93, 0x8E8E93),
        "expense.medical": series[5],
        "expense.education": adaptive(0x5F5F64, 0xB8B8BD),
        "expense.housing": series[6],
        "expense.transfer": series[7],
        "income.salary": series[0],
        "income.bonus": series[1],
        "income.transfer": series[2],
        "income.refund": series[3],
        "income.investment": series[4]
    ]

    static func color(for categoryID: String?) -> Color {
        guard let categoryID, let color = categoryColors[categoryID] else {
            return adaptive(0xA9A9AE, 0x6C6C70)
        }
        return color
    }

    private static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? uiColor(dark) : uiColor(light) })
    }

    private static func uiColor(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
