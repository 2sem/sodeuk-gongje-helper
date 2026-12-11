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
    public private(set) var rulesSource: TaxRulesSource
    public private(set) var rulesLastChecked: Date?
    /// "새 세법 규칙 적용" 안내. 화면에서 보여준 뒤 nil로 지워요.
    public var rulesUpdateNotice: String?
    public var profile: TaxProfile {
        didSet {
            guard profile != oldValue else { return }
            recalculate()
            profileUseCases.save(profile)
        }
    }

    /// 12월 연말 알림. 켤 때 알림 권한을 요청해요.
    public private(set) var remindersEnabled: Bool
    /// 알림 권한이 거부돼서 켜지 못했을 때.
    public private(set) var remindersDenied = false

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
    private let reminderScheduler: ReminderScheduler?
    private var reminderTask: Task<Void, Never>?
    private static let onboardingKey = "hasCompletedOnboarding"
    private static let remindersKey = "yearEndRemindersEnabled"

    public init(
        taxYear: Int,
        profileUseCases: ProfileUseCases,
        rulesUseCases: TaxRulesUseCases,
        calculateTax: CalculateTaxUseCase = .init(),
        generateTips: GenerateSavingTipsUseCase = .init(),
        estimatePlan: EstimateSpendingPlanUseCase = .init(),
        defaults: UserDefaults = .standard,
        reminderScheduler: ReminderScheduler? = nil,
        now: @escaping () -> Date = Date.init
    ) {
        self.taxYear = taxYear
        self.profileUseCases = profileUseCases
        self.rulesUseCases = rulesUseCases
        self.calculateTax = calculateTax
        self.generateTips = generateTips
        self.estimatePlan = estimatePlan
        self.defaults = defaults
        self.reminderScheduler = reminderScheduler
        self.remindersEnabled = reminderScheduler != nil && defaults.bool(forKey: Self.remindersKey)
        self.now = now
        let rules = rulesUseCases.current(for: taxYear)
        let profile = profileUseCases.load()
        self.rules = rules
        self.rulesSource = rulesUseCases.source(of: rules)
        self.rulesLastChecked = rulesUseCases.lastChecked(for: taxYear)
        self.profile = profile
        self.result = calculateTax.execute(profile: profile, rules: rules)
        self.hasCompletedOnboarding = defaults.bool(forKey: Self.onboardingKey) || !profile.isEmpty
        self.tips = generateTips.execute(profile: profile, rules: rules)
        self.plan = estimatePlan.execute(profile: profile, rules: rules)
        // A new tax year has no reminders scheduled yet.
        if remindersEnabled { rescheduleReminders() }
    }

    public var daysLeft: Int? { TaxCalendar.daysLeft(in: taxYear, now: now()) }

    /// 귀속연도가 끝나고 회사에 서류를 낼 때 (1~2월).
    public var isSettlementPeriod: Bool { daysLeft == nil }

    /// 올해 규칙이 아직 없어서 이전 연도 규칙으로 추정 중이면 그 연도.
    public var rulesFallbackYear: Int? {
        if case .bundledFallback(let year) = rulesSource { return year }
        return nil
    }

    public var calculator: YearEndTaxCalculator { YearEndTaxCalculator(rules: rules) }

    /// Sum of priced tips the user can still act on.
    public var potentialSaving: Int {
        tips.compactMap(\.estimatedSaving).reduce(0, +)
    }

    public func refreshRules() async {
        let newer = await rulesUseCases.refresh(for: taxYear)
        rulesLastChecked = rulesUseCases.lastChecked(for: taxYear)
        guard let newer else { return }
        rules = newer
        rulesSource = rulesUseCases.source(of: newer)
        rulesUpdateNotice = "새 세법 규칙 v\(newer.version)을 적용했어요"
        recalculate()
    }

    /// Whether the reminder toggle can be shown (a scheduler exists and Dec 31 hasn't passed).
    public var canScheduleReminders: Bool { reminderScheduler != nil && !isSettlementPeriod }

    public var monthlyCardPlan: MonthlyCardPlan? {
        guard !isSettlementPeriod, let guide = plan.guides.first(where: { $0.kind == .card }) else { return nil }
        return MonthlyCardPlan.make(
            guide: guide, card: profile.card, salary: profile.salary, rates: rules.card, taxYear: taxYear, now: now()
        )
    }

    public var reminders: [YearEndReminder] {
        YearEndReminderPlanner.reminders(plan: plan, taxLeft: result.totalTax, taxYear: taxYear, now: now())
    }

    public func setRemindersEnabled(_ enabled: Bool) async {
        guard let reminderScheduler else { return }
        remindersDenied = false
        if enabled, !(await reminderScheduler.requestAuthorization()) {
            remindersDenied = true
            remindersEnabled = false
        } else {
            remindersEnabled = enabled
        }
        defaults.set(remindersEnabled, forKey: Self.remindersKey)
        rescheduleReminders()
    }

    /// Re-plans the reminders with the latest remaining amounts (called after every profile or rule change).
    public func rescheduleReminders() {
        guard let reminderScheduler else { return }
        let reminders = remindersEnabled ? self.reminders : []
        reminderTask?.cancel()
        reminderTask = Task {
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            await reminderScheduler.replace(with: reminders)
        }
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
        if remindersEnabled { rescheduleReminders() }
    }
}
