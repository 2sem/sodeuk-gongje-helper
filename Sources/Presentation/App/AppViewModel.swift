import Domain
import Foundation
import Observation

@Observable
@MainActor
public final class AppViewModel {
    public let taxYear: Int
    public private(set) var rules: TaxRules
    public private(set) var result: TaxResult
    public private(set) var tips: [SavingTip] = []
    public private(set) var plan: SpendingPlan
    public var profile: TaxProfile {
        didSet {
            guard profile != oldValue else { return }
            recalculate()
            profileUseCases.save(profile)
        }
    }

    public var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: Self.onboardingKey) }
    }

    private let profileUseCases: ProfileUseCases
    private let rulesUseCases: TaxRulesUseCases
    private let calculateTax: CalculateTaxUseCase
    private let generateTips: GenerateSavingTipsUseCase
    private let estimatePlan: EstimateSpendingPlanUseCase
    private let defaults: UserDefaults
    private let now: () -> Date
    private static let onboardingKey = "hasCompletedOnboarding"

    public init(
        taxYear: Int,
        profileUseCases: ProfileUseCases,
        rulesUseCases: TaxRulesUseCases,
        calculateTax: CalculateTaxUseCase = .init(),
        generateTips: GenerateSavingTipsUseCase = .init(),
        estimatePlan: EstimateSpendingPlanUseCase = .init(),
        defaults: UserDefaults = .standard,
        now: @escaping () -> Date = Date.init
    ) {
        self.taxYear = taxYear
        self.profileUseCases = profileUseCases
        self.rulesUseCases = rulesUseCases
        self.calculateTax = calculateTax
        self.generateTips = generateTips
        self.estimatePlan = estimatePlan
        self.defaults = defaults
        self.now = now
        let rules = rulesUseCases.current(for: taxYear)
        let profile = profileUseCases.load()
        self.rules = rules
        self.profile = profile
        self.result = calculateTax.execute(profile: profile, rules: rules)
        self.hasCompletedOnboarding = defaults.bool(forKey: Self.onboardingKey) || !profile.isEmpty
        self.tips = generateTips.execute(profile: profile, rules: rules)
        self.plan = estimatePlan.execute(profile: profile, rules: rules)
    }

    public var daysLeft: Int? { TaxCalendar.daysLeft(in: taxYear, now: now()) }

    public var calculator: YearEndTaxCalculator { YearEndTaxCalculator(rules: rules) }

    /// Sum of priced tips the user can still act on.
    public var potentialSaving: Int {
        tips.compactMap(\.estimatedSaving).reduce(0, +)
    }

    public func refreshRules() async {
        guard let newer = await rulesUseCases.refresh(for: taxYear) else { return }
        rules = newer
        recalculate()
    }

    public func applySocialInsuranceEstimate() {
        let estimate = calculator.estimatedSocialInsurance(salary: profile.salary)
        profile.nationalPension = estimate.nationalPension
        profile.healthInsurance = estimate.health
        profile.employmentInsurance = estimate.employment
    }

    public func reset() {
        profileUseCases.reset()
        profile = TaxProfile()
        hasCompletedOnboarding = false
    }

    /// Preview: what would the result be with this profile instead?
    public func preview(_ change: (inout TaxProfile) -> Void) -> TaxResult {
        var copy = profile
        change(&copy)
        return calculateTax.execute(profile: copy, rules: rules)
    }

    private func recalculate() {
        result = calculateTax.execute(profile: profile, rules: rules)
        tips = generateTips.execute(profile: profile, rules: rules)
        plan = estimatePlan.execute(profile: profile, rules: rules)
    }
}
