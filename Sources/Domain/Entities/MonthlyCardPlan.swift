import Foundation

/// The card guide split over the months left: 신용카드 up to the 25% threshold, then 체크카드·현금영수증 (30%).
public struct MonthlyCardPlan: Equatable, Sendable {
    public struct Month: Equatable, Identifiable, Sendable {
        public var month: Int
        public var credit: Int
        public var debit: Int

        public var id: Int { month }
        public var total: Int { credit + debit }
    }

    /// 문턱까지 더 써야 하는 금액 (어떤 카드든 혜택이 없으니 혜택 많은 신용카드로).
    public var creditLeft: Int
    /// 문턱을 넘은 뒤 최대 혜택까지 체크카드·현금영수증으로 쓸 금액.
    public var debitLeft: Int
    public var months: [Month]

    public var isComplete: Bool { creditLeft + debitLeft == 0 }

    /// `nil` once the 귀속연도 is over or when the card deduction doesn't apply.
    /// `card` is what's already spent. Below the threshold (`guide.startsAfter`) no card earns anything,
    /// so that part goes on 신용카드. Credit spent past the threshold earns half the 체크카드 rate,
    /// and 대중교통·전통시장 only help reach the threshold (they have their own extra limit).
    public static func make(
        guide: SpendingGuide,
        card: CardSpending,
        taxYear: Int,
        now: Date,
        calendar: Calendar = .init(identifier: .gregorian)
    ) -> MonthlyCardPlan? {
        guard guide.kind == .card, guide.isEligible else { return nil }
        let comps = calendar.dateComponents([.year, .month], from: now)
        guard let year = comps.year, let month = comps.month, year <= taxYear else { return nil }

        let threshold = guide.startsAfter
        let debitLike = max(0, card.debit) + max(0, card.culture)
        let spent = max(0, card.credit) + debitLike + max(0, card.market) + max(0, card.transit)
        let creditLeft = max(0, threshold - spent)
        let debitDone = max(0, debitLike - max(0, threshold - card.credit)) + max(0, card.credit - threshold) / 2
        let debitLeft = max(0, guide.fullBenefitAt - threshold - debitDone)
        let first = year < taxYear ? 1 : month

        var credit = creditLeft
        var debit = debitLeft
        let months = (first...12).map { m in
            let target = roundUp((credit + debit) / (13 - m))
            let c = min(credit, target)
            let d = min(debit, target - c)
            credit -= c
            debit -= d
            return Month(month: m, credit: c, debit: d)
        }
        return MonthlyCardPlan(creditLeft: creditLeft, debitLeft: debitLeft, months: months)
    }

    private static func roundUp(_ value: Int) -> Int {
        (value + 9_999) / 10_000 * 10_000
    }
}
