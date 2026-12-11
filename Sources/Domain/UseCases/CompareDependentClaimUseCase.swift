/// "부모님 공제, 나와 형제자매(배우자) 중 누가 받을까?"
/// Only one person can claim a dependent, so this prices the same dependent on both sides.
/// The other person is modelled from salary, 4대보험 (estimated) and the optional deductions saved on the dependent.
/// The dependent's medical bills move with the claim.
public struct CompareDependentClaimUseCase: Sendable {
    public enum Claimant: Equatable, Sendable {
        case me
        case other
    }

    public struct Result: Equatable, Sendable {
        /// 내가 받을 때 줄어드는 세금 (지방소득세 포함)
        public var mySaving: Int
        /// 상대가 받을 때 줄어드는 세금 (지방소득세 포함)
        public var otherSaving: Int
        public var myMarginalRate: Double
        public var otherMarginalRate: Double
        /// 상대가 부모님 공제 없이 낼 세금 (지방소득세 포함). 0에 가까우면 공제해도 줄일 세금이 없어요.
        public var otherTaxBefore: Int
        /// nil이면 차이가 없어요
        public var recommended: Claimant?

        public var difference: Int { abs(mySaving - otherSaving) }
    }

    public init() {}

    public func execute(profile: TaxProfile, dependentID: DependentInfo.ID, otherSalary: Int, rules: TaxRules) -> Result? {
        guard let dependent = profile.dependents.first(where: { $0.id == dependentID }) else { return nil }
        let calculator = YearEndTaxCalculator(rules: rules)
        let planner = EstimateSpendingPlanUseCase()

        let medical = max(0, dependent.medicalExpense ?? 0)
        func addMedical(_ p: inout TaxProfile) {
            if dependent.age >= 65 || dependent.isDisabled {
                p.medicalSelfAndSpecial += medical
            } else {
                p.medicalGeneral += medical
            }
        }

        var myBase = planner.baseProfile(from: profile, calculator: calculator)
        myBase.medicalGeneral = profile.medicalGeneral
        myBase.medicalSelfAndSpecial = profile.medicalSelfAndSpecial
        myBase.medicalPremature = profile.medicalPremature
        myBase.medicalInfertility = profile.medicalInfertility
        var meWithout = myBase
        meWithout.dependents.removeAll { $0.id == dependentID }
        var meWithProfile = myBase
        addMedical(&meWithProfile)
        let myWith = calculator.calculate(meWithProfile)
        let mySaving = max(0, calculator.calculate(meWithout).totalTax - myWith.totalTax)

        var otherWithout = TaxProfile()
        otherWithout.salary = max(0, otherSalary)
        otherWithout = planner.baseProfile(from: otherWithout, calculator: calculator)
        otherWithout.dependents = (0..<max(0, dependent.otherClaimantDependents ?? 0)).map { _ in
            DependentInfo(relation: .other, age: 40)
        }
        let card = max(0, dependent.otherClaimantCard ?? 0)
        let cardThreshold = Int(Double(otherWithout.salary) * rules.card.thresholdRate)
        otherWithout.card.credit = min(card, cardThreshold)
        otherWithout.card.debit = card - otherWithout.card.credit
        let pension = max(0, dependent.otherClaimantPension ?? 0)
        otherWithout.pensionSavings = min(pension, rules.pension.savingsCap)
        otherWithout.irp = pension - otherWithout.pensionSavings
        var otherWithProfile = otherWithout
        otherWithProfile.dependents.append(dependent)
        addMedical(&otherWithProfile)
        let otherTaxBefore = calculator.calculate(otherWithout).totalTax
        let otherWith = calculator.calculate(otherWithProfile)
        let otherSaving = max(0, otherTaxBefore - otherWith.totalTax)

        let recommended: Claimant? = mySaving == otherSaving ? nil : (mySaving > otherSaving ? .me : .other)
        return Result(
            mySaving: mySaving,
            otherSaving: otherSaving,
            myMarginalRate: myWith.marginalRate,
            otherMarginalRate: otherWith.marginalRate,
            otherTaxBefore: otherTaxBefore,
            recommended: recommended
        )
    }
}
