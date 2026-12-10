import Foundation

/// Korean currency formatting shared by Domain messages and Presentation.
public enum Money {
    private static let grouping: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "ko_KR")
        return f
    }()

    /// 1,234,000원
    public static func won(_ value: Int) -> String {
        (grouping.string(from: NSNumber(value: value)) ?? "\(value)") + "원"
    }

    /// 123만원 / 1억 2,300만원 / 9,800원
    public static func short(_ value: Int) -> String {
        let sign = value < 0 ? "-" : ""
        let v = abs(value)
        if v < 10_000 { return sign + won(v) }
        let eok = v / 100_000_000
        let man = (v % 100_000_000) / 10_000
        var parts: [String] = []
        if eok > 0 { parts.append("\(grouping.string(from: NSNumber(value: eok)) ?? "\(eok)")억") }
        if man > 0 { parts.append("\(grouping.string(from: NSNumber(value: man)) ?? "\(man)")만") }
        return sign + parts.joined(separator: " ") + "원"
    }

    public static func percent(_ rate: Double) -> String {
        let value = rate * 100
        if value.rounded() == value { return "\(Int(value))%" }
        return String(format: "%.1f%%", value)
    }
}
