import Foundation

/// Main feature: for an annual salary (and family situation), estimate how much to spend in each
/// category to start getting a benefit and to get the full benefit, priced by the real calculator.
public struct EstimateSpendingPlanUseCase: Sendable {
    private let step = 10_000

    public init() {}

    public func execute(profile: TaxProfile, rules: TaxRules) -> SpendingPlan {
        let calculator = YearEndTaxCalculator(rules: rules)
        guard profile.salary > 0 else {
            return SpendingPlan(salary: 0, baseTax: 0, guides: [], combinedSpend: 0, combinedSaving: 0, familyBenefits: [], combinedSavingsPortion: 0, combinedLivingPortion: 0)
        }
        let base = baseProfile(from: profile, calculator: calculator)
        let baseTax = calculator.calculate(base).totalTax

        let guides = SpendingGuide.Kind.allCases.map { kind in
            guide(kind, base: base, baseTax: baseTax, current: profile, calculator: calculator, rules: rules)
        }

        let planned = guides.filter { $0.isEligible && $0.isPlannable }
        var combined = base
        for g in planned { apply(g.kind, amount: g.fullBenefitAt, to: &combined, rules: rules) }
        let combinedSaving = baseTax - calculator.calculate(combined).totalTax

        var filled = base
        var filledSpend = 0
        for g in planned {
            let amount = min(g.currentSpend, g.fullBenefitAt)
            filledSpend += amount
            apply(g.kind, amount: amount, to: &filled, rules: rules)
        }
        let filledSaving = min(combinedSaving, max(0, baseTax - calculator.calculate(filled).totalTax))

        return SpendingPlan(
            salary: profile.salary,
            baseTax: baseTax,
            guides: guides.sorted { lhs, rhs in
                if lhs.isEligible != rhs.isEligible { return lhs.isEligible }
                return lhs.returnRate > rhs.returnRate
            },
            combinedSpend: planned.reduce(0) { $0 + $1.fullBenefitAt },
            combinedSaving: combinedSaving,
            familyBenefits: familyBenefits(base: base, baseTax: baseTax, calculator: calculator),
            combinedSavingsPortion: planned.filter { $0.moneyType == .savings }.reduce(0) { $0 + $1.fullBenefitAt },
            combinedLivingPortion: planned.filter { $0.moneyType == .living }.reduce(0) { $0 + $1.fullBenefitAt },
            combinedCurrentSpend: filledSpend,
            combinedCurrentSaving: filledSaving
        )
    }

    /// Prices each family member by recalculating without them.
    func familyBenefits(base: TaxProfile, baseTax: Int, calculator: YearEndTaxCalculator) -> [FamilyBenefit] {
        let rules = calculator.rules
        let personal = rules.personal
        func saving(_ change: (inout TaxProfile) -> Void) -> Int {
            var without = base
            change(&without)
            return max(0, calculator.calculate(without).totalTax - baseTax)
        }
        func noTaxReason(_ saving: Int) -> String? {
            saving == 0 && baseTax == 0 ? "낼 세금이 이미 0원이라 효과가 없어요" : nil
        }

        var benefits: [FamilyBenefit] = []
        if base.hasSpouseDeduction {
            let s = saving { $0.hasSpouseDeduction = false; $0.isSpouseDisabled = false }
            benefits.append(.init(member: .spouse, saving: s, ineligibleReason: noTaxReason(s)))
        }
        for child in base.children {
            let age = rules.taxYear - child.birthYear
            let s = saving { $0.children.removeAll { $0.id == child.id } }
            let reason = !child.isDisabled && age > personal.childMaxAge
                ? "만 \(personal.childMaxAge)세가 넘은 자녀는 기본공제 대상이 아니에요 (장애인은 나이 무관)"
                : noTaxReason(s)
            benefits.append(.init(member: .child(child.id), saving: s, ineligibleReason: reason))
        }
        for dependent in base.dependents {
            let s = saving { $0.dependents.removeAll { $0.id == dependent.id } }
            var reason: String?
            if !dependent.isDisabled {
                switch dependent.relation {
                case .parent where dependent.age < personal.parentMinAge:
                    reason = "부모·조부모는 만 \(personal.parentMinAge)세 이상이어야 해요 (장애인은 나이 무관)"
                case .sibling where dependent.age > personal.childMaxAge && dependent.age < personal.parentMinAge:
                    reason = "형제자매는 만 \(personal.childMaxAge)세 이하 또는 \(personal.parentMinAge)세 이상이어야 해요"
                default:
                    break
                }
            }
            benefits.append(.init(member: .dependent(dependent.id), saving: s, ineligibleReason: reason ?? noTaxReason(s)))
        }
        return benefits
    }

    /// The user's salary and family, with every spending category cleared, so each guide answers
    /// "from zero, how much should I spend?". 4대보험 is estimated when not entered.
    func baseProfile(from profile: TaxProfile, calculator: YearEndTaxCalculator) -> TaxProfile {
        var base = profile
        for kind in SpendingGuide.Kind.allCases { apply(kind, amount: 0, to: &base, rules: calculator.rules) }
        base.card = CardSpending()
        base.medicalSelfAndSpecial = 0
        base.medicalPremature = 0
        base.medicalInfertility = 0
        base.disabledInsurancePremium = 0
        base.generalDonation = 0
        base.selfEducation = 0
        base.children = base.children.map { var c = $0; c.educationExpense = 0; return c }
        base.leaseLoanRepayment = 0
        base.mortgageInterest = 0
        base.prepaidIncomeTax = 0
        base.prepaidTaxSource = .payslip
        if base.nationalPension + base.healthInsurance + base.employmentInsurance == 0 {
            let estimate = calculator.estimatedSocialInsurance(salary: base.salary)
            base.nationalPension = estimate.nationalPension
            base.healthInsurance = estimate.health
            base.employmentInsurance = estimate.employment
        }
        return base
    }

    /// Tax saved (지방소득세 포함) by spending `amount` in `kind`, measured the same way as the guide.
    public func saving(_ kind: SpendingGuide.Kind, amount: Int, profile: TaxProfile, rules: TaxRules) -> Int {
        let calculator = YearEndTaxCalculator(rules: rules)
        let start = startProfile(kind, base: baseProfile(from: profile, calculator: calculator), calculator: calculator)
        var p = start
        apply(kind, amount: amount, to: &p, rules: rules)
        return max(0, calculator.calculate(start).totalTax - calculator.calculate(p).totalTax)
    }

    private func startProfile(_ kind: SpendingGuide.Kind, base: TaxProfile, calculator: YearEndTaxCalculator) -> TaxProfile {
        var start = base
        // 대중교통 추가 한도는 기본 카드 한도를 다 채운 뒤에 쓰여요.
        if kind == .cardExtra {
            let rules = calculator.rules
            let cardMax = cardThreshold(base.salary, rules: rules)
                + Int((Double(calculator.calculate(base).cardBaseLimit) / rules.card.debitRate).rounded(.up))
            apply(.card, amount: cardMax, to: &start, rules: rules)
        }
        return start
    }

    /// Writes `amount` into the profile field(s) for `kind`.
    public func apply(_ kind: SpendingGuide.Kind, amount: Int, to profile: inout TaxProfile, rules: TaxRules) {
        switch kind {
        case .hometown: profile.hometownDonation = amount
        case .political: profile.politicalDonation = amount
        case .pension:
            profile.pensionSavings = min(amount, rules.pension.savingsCap)
            profile.irp = max(0, amount - rules.pension.savingsCap)
        case .card:
            // 문턱까지는 신용카드, 넘은 뒤에는 공제율이 높은 체크카드·현금영수증으로 쓰는 전략.
            let threshold = cardThreshold(profile.salary, rules: rules)
            profile.card.credit = min(amount, threshold)
            profile.card.debit = max(0, amount - threshold)
        case .cardExtra: profile.card.transit = amount
        case .rent:
            profile.monthlyRentPaid = amount
            if amount > 0 { profile.isHomeless = true }
        case .subscription: profile.subscriptionSavings = amount
        case .medical: profile.medicalGeneral = amount
        case .medicalSelf: profile.medicalSelfAndSpecial = amount
        case .insurance: profile.insurancePremium = amount
        case .growthFund: profile.growthFundInvestment = amount
        }
    }

    private func cardThreshold(_ salary: Int, rules: TaxRules) -> Int {
        Int((Double(salary) * rules.card.thresholdRate).rounded(.up))
    }

    private func currentAmount(_ kind: SpendingGuide.Kind, in p: TaxProfile) -> Int {
        switch kind {
        case .hometown: p.hometownDonation
        case .political: p.politicalDonation
        case .pension: min(p.pensionSavings, 6_000_000) + p.irp
        case .card: p.card.credit + p.card.debit + p.card.culture + p.card.market
        case .cardExtra: p.card.transit
        case .rent: p.monthlyRentPaid
        case .subscription: p.subscriptionSavings
        case .medical: p.medicalGeneral
        case .medicalSelf: p.medicalSelfAndSpecial
        case .insurance: p.insurancePremium
        case .growthFund: p.growthFundInvestment
        }
    }

    private func guide(
        _ kind: SpendingGuide.Kind,
        base: TaxProfile,
        baseTax: Int,
        current: TaxProfile,
        calculator: YearEndTaxCalculator,
        rules: TaxRules
    ) -> SpendingGuide {
        let salary = base.salary
        let start = startProfile(kind, base: base, calculator: calculator)
        let startTax = calculator.calculate(start).totalTax

        func saving(_ amount: Int) -> Int {
            var p = start
            apply(kind, amount: amount, to: &p, rules: rules)
            return startTax - calculator.calculate(p).totalTax
        }

        let scanCap = upperBound(kind, salary: salary, tax: startTax, rules: rules)
        let maxSaving = max(0, saving(scanCap))
        let fullAt = maxSaving > 0 ? smallest(upTo: scanCap) { saving($0) >= maxSaving } : 0
        let firstPositive = maxSaving > 0 ? smallest(upTo: fullAt) { saving($0) > 0 } : 0
        let startsAfter = max(0, firstPositive - step)
        let currentSpend = currentAmount(kind, in: current)

        let sampleMax = max(fullAt, scanCap / 2, step) * 6 / 5
        let curve = (0...24).map { i -> SpendingGuide.Point in
            let spend = (sampleMax * i / 24) / step * step
            return .init(spend: spend, saving: max(0, saving(spend)))
        }

        return SpendingGuide(
            kind: kind,
            moneyType: moneyType(kind),
            startsAfter: startsAfter,
            fullBenefitAt: fullAt,
            maxSaving: maxSaving,
            currentSpend: currentSpend,
            currentSaving: max(0, saving(currentSpend)),
            ineligibleReason: ineligibleReason(kind, profile: current, salary: salary, rules: rules, baseTax: baseTax, maxSaving: maxSaving),
            curve: curve
        )
    }

    /// Smallest multiple of `step` in 0...upper satisfying a monotone predicate.
    private func smallest(upTo upper: Int, where predicate: (Int) -> Bool) -> Int {
        var lo = 0
        var hi = (upper + step - 1) / step
        while lo < hi {
            let mid = (lo + hi) / 2
            if predicate(mid * step) { hi = mid } else { lo = mid + 1 }
        }
        return min(upper, lo * step)
    }

    /// Spend at which the legal limit (or zero tax, for uncapped items) is certainly reached.
    private func upperBound(_ kind: SpendingGuide.Kind, salary: Int, tax: Int, rules: TaxRules) -> Int {
        switch kind {
        case .hometown: 200_000
        case .political: 100_000
        case .pension: rules.pension.totalCap
        case .card:
            cardThreshold(salary, rules: rules)
                + Int((Double(rules.card.baseLimitLow + rules.card.perChildLow * rules.card.maxBonusChildren) / rules.card.debitRate).rounded(.up))
        case .cardExtra: Int((Double(rules.card.extraLimitLow) / rules.card.transitRate).rounded(.up))
        case .rent: rules.rent.cap
        case .subscription: rules.housing.subscriptionCap
        case .medical: Int((Double(salary) * rules.medical.thresholdRate).rounded(.up)) + rules.medical.generalCap
        case .medicalSelf: Int((Double(salary) * rules.medical.thresholdRate).rounded(.up)) + Int((Double(tax) / rules.medical.rate).rounded(.up))
        case .insurance: rules.insurance.cap
        case .growthFund: 70_000_000
        }
    }

    private func moneyType(_ kind: SpendingGuide.Kind) -> SpendingGuide.MoneyType {
        switch kind {
        case .hometown, .political: .donation
        case .pension, .subscription, .growthFund: .savings
        case .card, .cardExtra: .living
        case .rent, .medical, .medicalSelf, .insurance: .expense
        }
    }

    private func ineligibleReason(_ kind: SpendingGuide.Kind, profile: TaxProfile, salary: Int, rules: TaxRules, baseTax: Int, maxSaving: Int) -> String? {
        if baseTax == 0 { return "낼 세금이 0원이라 더 돌려받을 세금이 없어요" }
        switch kind {
        case .rent where salary > rules.rent.salaryLimit:
            return "총급여 \(Money.short(rules.rent.salaryLimit)) 이하만 받을 수 있어요"
        case .rent where !profile.isRenting:
            return "'월세 살아요'를 켜면 계산해 드려요"
        case .subscription where salary > rules.housing.subscriptionSalaryLimit:
            return "총급여 \(Money.short(rules.housing.subscriptionSalaryLimit)) 이하 무주택 세대주만 받을 수 있어요"
        case .subscription where !(profile.isHomeless && profile.isHouseholdHead):
            return "무주택 세대주만 받을 수 있어요"
        default:
            break
        }
        if maxSaving == 0 {
            switch kind {
            case .insurance, .medical, .medicalSelf:
                return "이것만으로는 표준세액공제(\(Money.short(rules.standardCredit)))보다 적어요. 의료비·교육비·기부금과 합치면 혜택이 생길 수 있어요"
            default:
                return "지금 조건에서는 줄어드는 세금이 없어요"
            }
        }
        return nil
    }
}
