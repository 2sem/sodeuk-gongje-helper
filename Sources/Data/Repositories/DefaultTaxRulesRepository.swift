import Domain
import Foundation

/// Bundled rules → cached remote rules → freshly fetched remote rules, newest version wins.
public final class DefaultTaxRulesRepository: TaxRulesRepository, @unchecked Sendable {
    private let remote: TaxRulesRemoteDataSource?
    private let defaults: UserDefaults
    private let bundled: [Int: TaxRules]

    public init(
        remote: TaxRulesRemoteDataSource?,
        defaults: UserDefaults = .standard,
        bundled: [TaxRules] = [.year2026]
    ) {
        self.remote = remote
        self.defaults = defaults
        self.bundled = Dictionary(uniqueKeysWithValues: bundled.map { ($0.taxYear, $0) })
    }

    private func cacheKey(_ year: Int) -> String { "taxRules.\(year)" }
    private func lastCheckedKey(_ year: Int) -> String { "taxRules.\(year).lastChecked" }

    private func bundledRules(for taxYear: Int) -> TaxRules {
        if let exact = bundled[taxYear] { return exact }
        let fallbackYear = bundled.keys.filter { $0 <= taxYear }.max() ?? bundled.keys.max()!
        var fallback = bundled[fallbackYear]!
        fallback.taxYear = taxYear
        return fallback
    }

    public func cachedRules(for taxYear: Int) -> TaxRules {
        let bundled = bundledRules(for: taxYear)
        guard
            let data = defaults.data(forKey: cacheKey(taxYear)),
            let cached = try? JSONDecoder().decode(TaxRules.self, from: data),
            cached.taxYear == taxYear,
            cached.validationProblems.isEmpty,
            cached.version > bundled.version || self.bundled[taxYear] == nil
        else { return bundled }
        return cached
    }

    public func refreshRules(for taxYear: Int) async -> TaxRules? {
        guard let remote else { return nil }
        let fetched: TaxRules?
        do {
            let candidates = try await remote.publishedRules(for: taxYear)
            fetched = candidates.first { $0.taxYear == taxYear && $0.validationProblems.isEmpty }
        } catch {
            return nil
        }
        defaults.set(Date(), forKey: lastCheckedKey(taxYear))
        let current = cachedRules(for: taxYear)
        guard let rules = fetched,
              rules.taxYear == taxYear,
              rules != current,
              rules.version > current.version || bundled[taxYear] == nil
        else { return nil }
        if let data = try? JSONEncoder().encode(rules) {
            defaults.set(data, forKey: cacheKey(taxYear))
        }
        return rules
    }

    public func source(of rules: TaxRules) -> TaxRulesSource {
        if bundled[rules.taxYear] == rules { return .bundled }
        let fallback = bundled.values.first { candidate in
            var copy = candidate
            copy.taxYear = rules.taxYear
            return copy == rules
        }
        if let fallback { return .bundledFallback(year: fallback.taxYear) }
        return .downloaded
    }

    public func lastChecked(for taxYear: Int) -> Date? {
        defaults.object(forKey: lastCheckedKey(taxYear)) as? Date
    }
}
