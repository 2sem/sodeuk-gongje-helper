import Foundation

public struct CalculateTaxUseCase: Sendable {
    public init() {}

    public func execute(profile: TaxProfile, rules: TaxRules) -> TaxResult {
        YearEndTaxCalculator(rules: rules).calculate(profile)
    }
}

public struct ProfileUseCases: Sendable {
    private let repository: TaxProfileRepository

    public init(repository: TaxProfileRepository) {
        self.repository = repository
    }

    public func load() -> TaxProfile {
        repository.load() ?? repository.loadPreviousYear()?.carriedOver() ?? TaxProfile()
    }
    public func save(_ profile: TaxProfile) { repository.save(profile) }
    public func reset() { repository.reset() }
}

public struct TaxRulesUseCases: Sendable {
    private let repository: TaxRulesRepository

    public init(repository: TaxRulesRepository) {
        self.repository = repository
    }

    public func current(for taxYear: Int) -> TaxRules { repository.cachedRules(for: taxYear) }
    public func refresh(for taxYear: Int) async -> TaxRules? { await repository.refreshRules(for: taxYear) }
    public func source(of rules: TaxRules) -> TaxRulesSource { repository.source(of: rules) }
    public func lastChecked(for taxYear: Int) -> Date? { repository.lastChecked(for: taxYear) }
}

public enum TaxCalendar {
    /// The 귀속연도 the user is preparing for: during Jan–Feb people settle last year.
    public static func targetTaxYear(now: Date = Date(), calendar: Calendar = .init(identifier: .gregorian)) -> Int {
        let comps = calendar.dateComponents([.year, .month], from: now)
        let year = comps.year ?? 2026
        return (comps.month ?? 12) <= 2 ? year - 1 : year
    }

    /// Days left until Dec 31 of `taxYear` (0 on the day, nil once passed).
    public static func daysLeft(in taxYear: Int, now: Date = Date(), calendar: Calendar = .init(identifier: .gregorian)) -> Int? {
        guard let end = calendar.date(from: DateComponents(year: taxYear, month: 12, day: 31)) else { return nil }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: end).day ?? 0
        return days >= 0 ? days : nil
    }
}
