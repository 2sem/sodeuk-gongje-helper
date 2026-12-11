import Foundation

public protocol TaxProfileRepository: Sendable {
    func load() -> TaxProfile?
    /// The previous 귀속연도's saved profile, used to start a new year.
    func loadPreviousYear() -> TaxProfile?
    func save(_ profile: TaxProfile)
    func reset()
}

public protocol ReminderScheduler: Sendable {
    /// Asks for notification permission if needed; `true` when notifications can be shown.
    func requestAuthorization() async -> Bool
    /// Replaces every pending year-end reminder with these (an empty list cancels them).
    func replace(with reminders: [YearEndReminder]) async
}

public enum TaxRulesSource: Equatable, Sendable {
    case bundled
    case downloaded
    /// No rules for this year yet; using the bundled rules of an earlier year.
    case bundledFallback(year: Int)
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
