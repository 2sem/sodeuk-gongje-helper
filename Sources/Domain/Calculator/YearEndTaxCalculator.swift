import Foundation

/// Pure 연말정산 calculator. Computes both 항목별 공제 and 표준세액공제 and returns the cheaper one.
public struct YearEndTaxCalculator: Sendable {
    public let rules: TaxRules

    public init(rules: TaxRules) {
        self.rules = rules
    }

    public func calculate(_ profile: TaxProfile) -> TaxResult {
        let itemized = compute(profile, standard: false)
        let standard = compute(profile, standard: true)
        return standard.determinedTax < itemized.determinedTax ? standard : itemized
    }

    // MARK: - Pipeline

    func compute(_ p: TaxProfile, standard: Bool) -> TaxResult {
        let salary = max(0, p.salary)
        let eid = min(rules.earnedIncomeDeduction.apply(to: salary), rules.earnedIncomeDeductionCap)
        let earnedIncome = salary - eid

        var deductions: [LineItem] = []
        let basic = personalBasic(p)
        let additional = personalAdditional(p, earnedIncome: earnedIncome)
        deductions.append(.init(kind: .personalBasic, amount: basic))
        deductions.append(.init(kind: .personalAdditional, amount: additional))
        deductions.append(.init(kind: .nationalPension, amount: max(0, p.nationalPension)))
        if !standard {
            deductions.append(.init(kind: .socialInsurance, amount: max(0, p.healthInsurance + p.employmentInsurance)))
        }

        // 종합한도(2,500만원) 대상 공제
        var capped: [LineItem] = []
        let (housing, subscription) = housingDeductions(p, salary: salary)
        if !standard {
            capped.append(.init(kind: .housingFund, amount: housing))
        }
        capped.append(.init(kind: .subscription, amount: subscription))
        let cardResult = cardDeduction(p, salary: salary)
        capped.append(.init(kind: .card, amount: cardResult.amount))
        capped.append(.init(kind: .growthFund, amount: rules.growthFund.apply(to: p.growthFundInvestment)))
        var remainingCap = rules.comprehensiveDeductionCap
        for item in capped {
            let allowed = min(item.amount, remainingCap)
            remainingCap -= allowed
            deductions.append(.init(kind: item.kind, amount: allowed))
        }

        let totalDeduction = deductions.reduce(0) { $0 + $1.amount }
        let taxBase = max(0, earnedIncome - totalDeduction)
        let calculatedTax = rules.incomeTax.apply(to: taxBase)

        var credits: [LineItem] = []
        let earnedCredit = min(
            rules.earnedIncomeCredit.schedule.apply(to: calculatedTax),
            rules.earnedIncomeCredit.limit(forSalary: salary)
        )
        credits.append(.init(kind: .earnedIncomeCredit, amount: earnedCredit))
        credits.append(.init(kind: .childCredit, amount: childCredit(p)))
        credits.append(.init(kind: .birthCredit, amount: birthCredit(p)))
        if p.marriedThisYear && rules.marriageCreditAvailable {
            credits.append(.init(kind: .marriageCredit, amount: rules.marriageCredit))
        }
        credits.append(.init(kind: .pensionCredit, amount: pensionCredit(p, salary: salary)))
        if standard {
            credits.append(.init(kind: .standardCredit, amount: rules.standardCredit))
        } else {
            credits.append(.init(kind: .insuranceCredit, amount: insuranceCredit(p)))
            credits.append(.init(kind: .medicalCredit, amount: medicalCredit(p, salary: salary)))
            credits.append(.init(kind: .educationCredit, amount: educationCredit(p)))
            credits.append(.init(kind: .donationCredit, amount: generalDonationCredit(p, earnedIncome: earnedIncome)))
            credits.append(.init(kind: .rentCredit, amount: rentCredit(p, salary: salary)))
        }
        credits.append(.init(kind: .hometownCredit, amount: rules.donation.hometown.apply(to: min(p.hometownDonation, rules.donation.hometownCap))))
        credits.append(.init(kind: .politicalCredit, amount: rules.donation.political.apply(to: p.politicalDonation)))

        // 세액공제는 산출세액을 넘을 수 없음: 앞 순서부터 소진
        var remainingTax = calculatedTax
        credits = credits.map { item in
            let used = min(item.amount, remainingTax)
            remainingTax -= used
            return LineItem(kind: item.kind, amount: used)
        }

        let determined = remainingTax
        let local = Int((Double(determined) * rules.localTaxRate).rounded(.down))

        let prepaidEstimated = p.effectivePrepaidTaxSource == .estimate
        return TaxResult(
            taxYear: rules.taxYear,
            salary: salary,
            earnedIncomeDeduction: eid,
            earnedIncome: earnedIncome,
            incomeDeductions: deductions.filter { $0.amount > 0 },
            taxBase: taxBase,
            calculatedTax: calculatedTax,
            taxCredits: credits.filter { $0.amount > 0 },
            determinedTax: determined,
            localTax: local,
            prepaidIncomeTax: prepaidEstimated ? estimatedPrepaidIncomeTax(p) : max(0, p.prepaidIncomeTax),
            isPrepaidEstimated: prepaidEstimated,
            usedStandardCredit: standard,
            marginalRate: taxBase > 0 ? rules.incomeTax.marginalRate(at: taxBase) : rules.incomeTax.tiers.first?.rate ?? 0,
            cardThreshold: cardResult.threshold,
            cardBaseLimit: cardResult.baseLimit
        )
    }

    // MARK: - 인적공제

    func eligibleChildren(_ p: TaxProfile) -> [ChildInfo] {
        p.children.filter { child in
            let age = rules.taxYear - child.birthYear
            return child.isDisabled || (age >= 0 && age <= rules.personal.childMaxAge)
        }
    }

    func eligibleDependents(_ p: TaxProfile) -> [DependentInfo] {
        p.dependents.filter { d in
            if d.isDisabled { return true }
            switch d.relation {
            case .parent: return d.age >= rules.personal.parentMinAge
            case .sibling: return d.age <= rules.personal.childMaxAge || d.age >= rules.personal.parentMinAge
            case .other: return true
            }
        }
    }

    func personalBasic(_ p: TaxProfile) -> Int {
        let count = 1 + (p.hasSpouseDeduction ? 1 : 0) + eligibleChildren(p).count + eligibleDependents(p).count
        return count * rules.personal.basic
    }

    func personalAdditional(_ p: TaxProfile, earnedIncome: Int) -> Int {
        let r = rules.personal
        var total = 0
        let elderly = eligibleDependents(p).filter { $0.age >= r.elderlyAge }.count
        total += elderly * r.elderly
        let disabledCount = (p.isSelfDisabled ? 1 : 0)
            + (p.hasSpouseDeduction && p.isSpouseDisabled ? 1 : 0)
            + eligibleChildren(p).filter(\.isDisabled).count
            + eligibleDependents(p).filter(\.isDisabled).count
        total += disabledCount * r.disabled
        if p.isSingleParent && !p.hasSpouseDeduction && !eligibleChildren(p).isEmpty {
            total += r.singleParent
        } else if p.isWoman && earnedIncome <= r.womanHeadIncomeLimit {
            let hasDependent = !eligibleChildren(p).isEmpty || !eligibleDependents(p).isEmpty
            if p.isMarried || p.hasSpouseDeduction || (p.isHouseholdHead && hasDependent) {
                total += r.womanHead
            }
        }
        return total
    }

    // MARK: - 주택자금·청약

    func housingDeductions(_ p: TaxProfile, salary: Int) -> (housing: Int, subscription: Int) {
        let h = rules.housing
        let eligibleHomelessHead = p.isHomeless && p.isHouseholdHead
        let lease = eligibleHomelessHead ? Int(Double(max(0, p.leaseLoanRepayment)) * h.leaseLoanRate) : 0
        var subscription = 0
        if eligibleHomelessHead && salary <= h.subscriptionSalaryLimit {
            subscription = Int(Double(min(max(0, p.subscriptionSavings), h.subscriptionCap)) * h.subscriptionRate)
        }
        // 주택임차차입금 + 청약저축 합산 400만원 한도 (청약 먼저 인정)
        subscription = min(subscription, h.leaseAndSubscriptionCap)
        let leaseAllowed = min(lease, h.leaseAndSubscriptionCap - subscription)
        var housing = leaseAllowed
        if p.mortgageInterest > 0 {
            let cap = p.mortgageType.cap
            housing = min(leaseAllowed + subscription + p.mortgageInterest, cap) - subscription
            housing = max(0, housing)
        }
        return (housing, subscription)
    }

    // MARK: - 신용카드 등

    struct CardResult {
        var amount: Int
        var threshold: Int
        var baseLimit: Int
    }

    func cardDeduction(_ p: TaxProfile, salary: Int) -> CardResult {
        let c = rules.card
        let low = salary <= c.salaryBoundary
        let credit = Double(max(0, p.card.credit) + (low ? 0 : max(0, p.card.culture)))
        let debit = Double(max(0, p.card.debit))
        let culture = low ? Double(max(0, p.card.culture)) : 0
        let market = Double(max(0, p.card.market))
        let transit = Double(max(0, p.card.transit))
        let threshold = Double(salary) * c.thresholdRate
        let bonusChildren = min(eligibleChildren(p).count, c.maxBonusChildren)
        let baseLimit = low
            ? c.baseLimitLow + bonusChildren * c.perChildLow
            : c.baseLimitHigh + bonusChildren * c.perChildHigh

        let total = credit + debit + culture + market + transit
        guard total > threshold, salary > 0 else {
            return CardResult(amount: 0, threshold: Int(threshold), baseLimit: baseLimit)
        }

        let gross = credit * c.creditRate + debit * c.debitRate + culture * c.cultureRate
            + market * c.marketRate + transit * c.transitRate
        let exclusion: Double
        if threshold <= credit {
            exclusion = threshold * c.creditRate
        } else if threshold <= credit + debit + culture {
            exclusion = credit * c.creditRate + (threshold - credit) * c.debitRate
        } else {
            exclusion = credit * c.creditRate + (debit + culture) * c.debitRate
                + (threshold - credit - debit - culture) * c.marketRate
        }
        let deductible = Int(max(0, gross - exclusion).rounded(.down))
        if deductible <= baseLimit {
            return CardResult(amount: deductible, threshold: Int(threshold), baseLimit: baseLimit)
        }
        let extraLimit = low ? c.extraLimitLow : c.extraLimitHigh
        let extraBase = Int((market * c.marketRate + transit * c.transitRate + culture * c.cultureRate).rounded(.down))
        let extra = min(deductible - baseLimit, extraBase, extraLimit)
        return CardResult(amount: baseLimit + extra, threshold: Int(threshold), baseLimit: baseLimit)
    }

    // MARK: - 세액공제

    func creditEligibleChildren(_ p: TaxProfile) -> Int {
        eligibleChildren(p).filter { child in
            let age = rules.taxYear - child.birthYear
            return age >= rules.child.minAge && !rules.child.excludedBirthYears.contains(child.birthYear)
        }.count
    }

    func childCredit(_ p: TaxProfile) -> Int {
        let n = creditEligibleChildren(p)
        let r = rules.child
        switch n {
        case 0: return 0
        case 1: return r.first
        default: return r.first + r.second + (n - 2) * r.additional
        }
    }

    func birthCredit(_ p: TaxProfile) -> Int {
        p.children
            .filter { $0.birthYear == rules.taxYear || $0.isAdoptedThisYear }
            .reduce(0) { total, child in
                let index = min(max(child.birthOrder, 1), rules.child.birth.count) - 1
                return total + rules.child.birth[index]
            }
    }

    func pensionCredit(_ p: TaxProfile, salary: Int) -> Int {
        let r = rules.pension
        let savings = min(max(0, p.pensionSavings), r.savingsCap)
        let base = min(savings + max(0, p.irp), r.totalCap)
        let rate = salary <= r.salaryBoundary ? r.lowSalaryRate : r.highSalaryRate
        return Int(Double(base) * rate)
    }

    func insuranceCredit(_ p: TaxProfile) -> Int {
        let r = rules.insurance
        return Int(Double(min(max(0, p.insurancePremium), r.cap)) * r.rate)
            + Int(Double(min(max(0, p.disabledInsurancePremium), r.cap)) * r.disabledRate)
    }

    func medicalCredit(_ p: TaxProfile, salary: Int) -> Int {
        let r = rules.medical
        var threshold = Int(Double(salary) * r.thresholdRate)
        func consume(_ amount: Int) -> Int {
            let used = min(max(0, amount), threshold)
            threshold -= used
            return max(0, amount) - used
        }
        let general = min(consume(p.medicalGeneral), r.generalCap)
        let special = consume(p.medicalSelfAndSpecial)
        let premature = consume(p.medicalPremature)
        let infertility = consume(p.medicalInfertility)
        return Int(Double(general + special) * r.rate + Double(premature) * r.prematureRate + Double(infertility) * r.infertilityRate)
    }

    func educationCredit(_ p: TaxProfile) -> Int {
        let r = rules.education
        var base = max(0, p.selfEducation)
        // 교육비는 기본공제대상자의 나이 요건을 보지 않아요 (소득세법 §59조의4③): 대학생 자녀가 20세를 넘어도 공제돼요.
        for child in p.children where rules.taxYear - child.birthYear >= 0 {
            switch child.schoolLevel {
            case .none: break
            case .preschool, .school: base += min(child.educationExpense, r.schoolCap)
            case .university: base += min(child.educationExpense, r.universityCap)
            }
        }
        return Int(Double(base) * r.rate)
    }

    func generalDonationCredit(_ p: TaxProfile, earnedIncome: Int) -> Int {
        let limit = Int(Double(earnedIncome) * rules.donation.generalIncomeLimitRate)
        return rules.donation.general.apply(to: min(max(0, p.generalDonation), limit))
    }

    func rentCredit(_ p: TaxProfile, salary: Int) -> Int {
        let r = rules.rent
        guard p.isHomeless, salary <= r.salaryLimit else { return 0 }
        let rate = salary <= r.boundary ? r.lowSalaryRate : r.highSalaryRate
        return Int(Double(min(max(0, p.monthlyRentPaid), r.cap)) * rate)
    }

}

public extension YearEndTaxCalculator {
    /// Pre-fills 국민연금·건강보험·고용보험 estimates from 총급여.
    func estimatedSocialInsurance(salary: Int) -> (nationalPension: Int, health: Int, employment: Int) {
        let s = rules.socialInsurance
        let monthly = salary / 12
        let pension = Int(Double(min(monthly, s.nationalPensionMonthlyCap)) * s.nationalPensionRate) * 12
        let health = Int(Double(salary) * (s.healthRate + s.longTermCareRate))
        let employment = Int(Double(salary) * s.employmentRate)
        return (pension, health, employment)
    }
}
