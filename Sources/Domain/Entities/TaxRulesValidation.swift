import Foundation

public extension TaxRules {
    /// Highest `schemaVersion` this app understands.
    static let supportedSchemaVersion = 1

    /// Sanity checks run before remote rules are used. Empty means the rules look usable.
    /// Every rate in `TaxRules` is a fraction (0.15, not 15) and every amount is a non-negative won value.
    var validationProblems: [String] {
        var problems: [String] = []
        if !(2020...2100).contains(taxYear) { problems.append("taxYear \(taxYear)") }
        if version < 1 { problems.append("version \(version)") }
        if let schemaVersion, schemaVersion > Self.supportedSchemaVersion {
            problems.append("schemaVersion \(schemaVersion) > \(Self.supportedSchemaVersion)")
        }
        if earnedIncomeCredit.limits.isEmpty { problems.append("earnedIncomeCredit.limits empty") }
        if child.birth.isEmpty { problems.append("child.birth empty") }
        let rates = incomeTax.tiers.map(\.rate)
        if rates != rates.sorted() { problems.append("incomeTax rates not ascending") }
        Self.check(self, path: "rules", into: &problems)
        return problems
    }

    private static let maxAmount = 10_000_000_000

    private static func check(_ value: Any, path: String, into problems: inout [String]) {
        switch value {
        case let rate as Double:
            if !rate.isFinite || rate < 0 || rate > 1 { problems.append("\(path) = \(rate)") }
        case let amount as Int:
            if amount < 0 || amount > maxAmount { problems.append("\(path) = \(amount)") }
        case let schedule as ProgressiveSchedule:
            if schedule.tiers.isEmpty { problems.append("\(path) empty") }
            let bounds = schedule.tiers.dropLast().map(\.upTo)
            if bounds.contains(where: { $0 == nil }) { problems.append("\(path) open tier before last") }
            let values = bounds.compactMap { $0 }
            if zip(values, values.dropFirst()).contains(where: { $0 >= $1 }) {
                problems.append("\(path) tiers not ascending")
            }
            children(of: schedule, path: path, into: &problems)
        default:
            children(of: value, path: path, into: &problems)
        }
    }

    private static func children(of value: Any, path: String, into problems: inout [String]) {
        for (index, child) in Mirror(reflecting: value).children.enumerated() {
            check(child.value, path: "\(path).\(child.label ?? String(index))", into: &problems)
        }
    }
}
