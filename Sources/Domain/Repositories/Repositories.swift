import Foundation

public protocol TaxProfileRepository: Sendable {
    func load() -> TaxProfile?
    func save(_ profile: TaxProfile)
    func reset()
}

public protocol TaxRulesRepository: Sendable {
    /// Rules available immediately (cached remote copy or bundled default).
    func cachedRules(for taxYear: Int) -> TaxRules
    /// Fetches newer rules from the remote source; returns `nil` when unavailable.
    func refreshRules(for taxYear: Int) async -> TaxRules?
}
