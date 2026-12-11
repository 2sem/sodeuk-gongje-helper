import Data
import Domain
import Foundation
import Presentation

/// Composition root: wires Data implementations into Domain use cases for Presentation.
@MainActor
enum AppContainer {
    static func makeAppViewModel() -> AppViewModel {
        let now = mockNow() ?? Date()
        let clock: @Sendable () -> Date = { mockNow() ?? Date() }
        let taxYear = TaxCalendar.targetTaxYear(now: now)
        let info = Bundle.main.infoDictionary
        let remote = SupabaseTaxRulesDataSource(
            url: info?["SUPABASE_URL"] as? String,
            anonKey: info?["SUPABASE_ANON_KEY"] as? String
        )
        let rulesRepository = DefaultTaxRulesRepository(remote: remote)
        let profileRepository = UserDefaultsTaxProfileRepository(taxYear: taxYear)
        let defaults = UserDefaults.standard
        if ProcessInfo.processInfo.arguments.contains("-resetForUITests") {
            profileRepository.reset()
            defaults.removeObject(forKey: "hasCompletedOnboarding")
        }
        return AppViewModel(
            taxYear: taxYear,
            profileUseCases: ProfileUseCases(repository: profileRepository),
            rulesUseCases: TaxRulesUseCases(repository: rulesRepository),
            reminderScheduler: LocalNotificationReminderScheduler(),
            now: clock
        )
    }

    /// Debug only: launch with `-mockNow 2027-01-20` to see another time of year.
    private nonisolated static func mockNow() -> Date? {
        #if DEBUG
        guard let raw = UserDefaults.standard.string(forKey: "mockNow") else { return nil }
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: raw)
        #else
        return nil
        #endif
    }
}
