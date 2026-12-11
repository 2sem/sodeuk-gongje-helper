/// 맞벌이 부부가 카드·의료비·자녀 공제를 어떻게 나누면 둘이 합친 세금이 가장 적은지 찾아요.
/// The spouse is modelled from salary alone, with 4대보험 estimated. Card spending is tried in 10% steps.
/// Only 일반 의료비 can move: a child's bills go with whoever claims the child, and 본인·65세 이상·장애인·난임 bills stay with me.
/// 미숙아·선천성이상아 bills always belong to a child, so they move with the children.
/// `medicalSelfAndSpecial` mixes my own bills with those of children aged 6 or under and disabled children,
/// so when such a child exists and that field is set, the children stay with me (the split can't be priced).
public struct CoupleSplitUseCase: Sendable {
    public enum Side: Equatable, Sendable {
        case me
        case spouse
    }

    public struct Result: Equatable, Sendable {
        /// 내 카드로 쓸 금액
        public var myCard: Int
        /// 배우자 카드로 쓸 금액
        public var spouseCard: Int
        public var medical: Side
        public var children: Side
        /// 추천대로 나눴을 때 부부 합산 세금 (지방소득세 포함)
        public var bestTax: Int
        /// 모두 내 쪽에 넣었을 때 부부 합산 세금
        public var allMeTax: Int

        public var saving: Int { max(0, allMeTax - bestTax) }
    }

    public init() {}

    public func execute(profile: TaxProfile, spouseSalary: Int, rules: TaxRules) -> Result? {
        guard spouseSalary > 0 else { return nil }
        let calculator = YearEndTaxCalculator(rules: rules)
        let planner = EstimateSpendingPlanUseCase()

        var myBase = profile
        myBase.hasSpouseDeduction = false
        myBase.isSpouseDisabled = false
        myBase.card = CardSpending()
        myBase.medicalGeneral = 0
        myBase.medicalPremature = 0
        myBase.children = []

        var spouseBase = TaxProfile()
        spouseBase.salary = spouseSalary
        spouseBase.isMarried = true
        spouseBase = planner.baseProfile(from: spouseBase, calculator: calculator)

        func addMedical(_ p: inout TaxProfile) {
            p.medicalGeneral += profile.medicalGeneral
        }
        func addChildren(_ p: inout TaxProfile) {
            p.children = profile.children
            p.medicalPremature += profile.medicalPremature
        }

        func tax(cardTenths: Int, medical: Side, children: Side) -> (tax: Int, myCard: Int) {
            var me = myBase
            var spouse = spouseBase
            me.card = profile.card.scaled(tenths: cardTenths)
            spouse.card = profile.card.scaled(tenths: 10 - cardTenths, remainderOf: me.card)
            if medical == .me { addMedical(&me) } else { addMedical(&spouse) }
            if children == .me { addChildren(&me) } else { addChildren(&spouse) }
            let total = calculator.calculate(me).totalTax + calculator.calculate(spouse).totalTax
            return (total, me.card.total)
        }

        let allMe = tax(cardTenths: 10, medical: .me, children: .me)
        var best = Result(
            myCard: allMe.myCard, spouseCard: 0, medical: .me, children: .me,
            bestTax: allMe.tax, allMeTax: allMe.tax
        )
        let cardSteps = profile.card.total > 0 ? Array(stride(from: 10, through: 0, by: -1)) : [10]
        for children in [Side.me, .spouse] where children == .me || canMoveChildren(profile, rules: rules) {
            let medicalSides: [Side] = !profile.children.isEmpty ? [children]
                : profile.medicalGeneral > 0 ? [.me, .spouse] : [.me]
            for medical in medicalSides {
                for tenths in cardSteps {
                    let candidate = tax(cardTenths: tenths, medical: medical, children: children)
                    if candidate.tax < best.bestTax {
                        best = Result(
                            myCard: candidate.myCard, spouseCard: profile.card.total - candidate.myCard,
                            medical: medical, children: children,
                            bestTax: candidate.tax, allMeTax: allMe.tax
                        )
                    }
                }
            }
        }
        return best
    }

    /// False when there are no children, or when `medicalSelfAndSpecial` may include a young or disabled child's bills.
    public func canMoveChildren(_ profile: TaxProfile, rules: TaxRules) -> Bool {
        guard !profile.children.isEmpty else { return false }
        let hasSpecialChild = profile.children.contains { $0.isDisabled || rules.taxYear - $0.birthYear <= 6 }
        return !(hasSpecialChild && profile.medicalSelfAndSpecial > 0)
    }
}

extension CardSpending {
    /// `tenths`/10 of each kind. With `remainderOf`, returns what's left after that share instead.
    func scaled(tenths: Int, remainderOf share: CardSpending? = nil) -> CardSpending {
        var out = CardSpending()
        if let share {
            out.credit = credit - share.credit
            out.debit = debit - share.debit
            out.culture = culture - share.culture
            out.market = market - share.market
            out.transit = transit - share.transit
        } else {
            out.credit = credit * tenths / 10
            out.debit = debit * tenths / 10
            out.culture = culture * tenths / 10
            out.market = market * tenths / 10
            out.transit = transit * tenths / 10
        }
        return out
    }
}
