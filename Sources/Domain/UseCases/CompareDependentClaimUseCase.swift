/// "부모님 공제, 나와 형제자매(배우자) 중 누가 받을까?"
/// Only one person can claim a dependent, so this prices the same dependent on both sides.
/// The other person is modelled from salary alone (no other family or spending), with 4대보험 estimated.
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
        /// nil이면 차이가 없어요
        public var recommended: Claimant?

        public var difference: Int { abs(mySaving - otherSaving) }
    }

    public init() {}

    public func execute(profile: TaxProfile, dependentID: DependentInfo.ID, otherSalary: Int, rules: TaxRules) -> Result? {
        guard let dependent = profile.dependents.first(where: { $0.id == dependentID }) else { return nil }
        let calculator = YearEndTaxCalculator(rules: rules)
        let planner = EstimateSpendingPlanUseCase()

        let myBase = planner.baseProfile(from: profile, calculator: calculator)
        var meWithout = myBase
        meWithout.dependents.removeAll { $0.id == dependentID }
        let myWith = calculator.calculate(myBase)
        let mySaving = max(0, calculator.calculate(meWithout).totalTax - myWith.totalTax)

        var otherWithout = TaxProfile()
        otherWithout.salary = max(0, otherSalary)
        otherWithout = planner.baseProfile(from: otherWithout, calculator: calculator)
        var otherWithProfile = otherWithout
        otherWithProfile.dependents = [dependent]
        let otherWith = calculator.calculate(otherWithProfile)
        let otherSaving = max(0, calculator.calculate(otherWithout).totalTax - otherWith.totalTax)

        let recommended: Claimant? = mySaving == otherSaving ? nil : (mySaving > otherSaving ? .me : .other)
        return Result(
            mySaving: mySaving,
            otherSaving: otherSaving,
            myMarginalRate: myWith.marginalRate,
            otherMarginalRate: otherWith.marginalRate,
            recommended: recommended
        )
    }
}
