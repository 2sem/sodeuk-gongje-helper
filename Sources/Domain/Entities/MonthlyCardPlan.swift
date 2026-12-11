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
    /// so that part goes on 신용카드. Past the threshold, what's already been deducted (at each kind's rate,
    /// 전통시장·대중교통 included, since they fill the base limit first) counts as 체크카드 spending done.
    public static func make(
        guide: SpendingGuide,
        card: CardSpending,
        salary: Int,
        rates: TaxRules.Card,
        taxYear: Int,
        now: Date,
        calendar: Calendar = .init(identifier: .gregorian)
    ) -> MonthlyCardPlan? {
        guard guide.kind == .card, guide.isEligible else { return nil }
        let comps = calendar.dateComponents([.year, .month], from: now)
        guard let year = comps.year, let month = comps.month, year <= taxYear else { return nil }

        let threshold = guide.startsAfter
        let spent = max(0, card.credit) + max(0, card.debit) + max(0, card.culture)
            + max(0, card.market) + max(0, card.transit)
        let creditLeft = max(0, threshold - spent)
        let debitDone = Int((deducted(card, threshold: threshold, salary: salary, rates: rates) / rates.debitRate).rounded())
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

    /// The card deduction earned so far before limits, in the same order as `YearEndTaxCalculator.cardDeduction`:
    /// the threshold is taken from 신용카드 first, then 체크카드·문화, then 전통시장·대중교통.
    private static func deducted(_ card: CardSpending, threshold: Int, salary: Int, rates: TaxRules.Card) -> Double {
        let low = salary <= rates.salaryBoundary
        let credit = Double(max(0, card.credit) + (low ? 0 : max(0, card.culture)))
        let debit = Double(max(0, card.debit))
        let culture = low ? Double(max(0, card.culture)) : 0
        let market = Double(max(0, card.market))
        let transit = Double(max(0, card.transit))
        let t = Double(threshold)
        guard credit + debit + culture + market + transit > t else { return 0 }
        let gross = credit * rates.creditRate + debit * rates.debitRate + culture * rates.cultureRate
            + market * rates.marketRate + transit * rates.transitRate
        let exclusion: Double
        if t <= credit {
            exclusion = t * rates.creditRate
        } else if t <= credit + debit + culture {
            exclusion = credit * rates.creditRate + (t - credit) * rates.debitRate
        } else {
            exclusion = credit * rates.creditRate + (debit + culture) * rates.debitRate + (t - credit - debit - culture) * rates.marketRate
        }
        return max(0, gross - exclusion)
    }

    private static func roundUp(_ value: Int) -> Int {
        (value + 9_999) / 10_000 * 10_000
    }
}
