import Foundation

public protocol TaxProfileRepository: Sendable {
    func load() -> TaxProfile?
    func save(_ profile: TaxProfile)
    func reset()
}

public enum TaxRulesSource: Equatable, Sendable {
    case bundled
    case downloaded
}

public protocol TaxRulesRepository: Sendable {
    /// Rules available immediately (cached remote copy or bundled default).
    func cachedRules(for taxYear: Int) -> TaxRules
    /// Fetches newer rules from the remote source; returns `nil` when unavailable.
    func refreshRules(for taxYear: Int) async -> TaxRules?
    /// Whether these rules are the bundled default or a downloaded copy.
    func source(of rules: TaxRules) -> TaxRulesSource
    /// Last time the remote source answered, whether or not it had newer rules.
    func lastChecked(for taxYear: Int) -> Date?
}
