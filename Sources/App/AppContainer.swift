import Data
import Domain
import Foundation
import Presentation

/// Composition root: wires Data implementations into Domain use cases for Presentation.
@MainActor
enum AppContainer {
    static func makeAppViewModel() -> AppViewModel {
        let taxYear = TaxCalendar.targetTaxYear()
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
            rulesUseCases: TaxRulesUseCases(repository: rulesRepository)
        )
    }
}
