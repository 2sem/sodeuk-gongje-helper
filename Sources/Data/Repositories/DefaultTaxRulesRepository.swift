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

    private func bundledRules(for taxYear: Int) -> TaxRules {
        if let exact = bundled[taxYear] { return exact }
        let fallbackYear = bundled.keys.filter { $0 <= taxYear }.max() ?? bundled.keys.max()!
        return bundled[fallbackYear]!
    }

    public func cachedRules(for taxYear: Int) -> TaxRules {
        let bundled = bundledRules(for: taxYear)
        guard
            let data = defaults.data(forKey: cacheKey(taxYear)),
            let cached = try? JSONDecoder().decode(TaxRules.self, from: data),
            cached.taxYear == taxYear,
            cached.version > bundled.version || bundled.taxYear != taxYear
        else { return bundled }
        return cached
    }

    public func refreshRules(for taxYear: Int) async -> TaxRules? {
        guard let remote else { return nil }
        do {
            guard let rules = try await remote.latestRules(for: taxYear),
                  rules.taxYear == taxYear,
                  rules.version > cachedRules(for: taxYear).version || bundled[taxYear] == nil
            else { return nil }
            if let data = try? JSONEncoder().encode(rules) {
                defaults.set(data, forKey: cacheKey(taxYear))
            }
            return rules
        } catch {
            return nil
        }
    }
}
