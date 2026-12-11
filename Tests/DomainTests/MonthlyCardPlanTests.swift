import XCTest
@testable import Domain

final class MonthlyCardPlanTests: XCTestCase {
    private let calendar = Calendar(identifier: .gregorian)

    private func guide(eligible: Bool = true) -> SpendingGuide {
        SpendingGuide(
            kind: .card,
            moneyType: .living,
            startsAfter: 15_000_000,
            fullBenefitAt: 25_000_000,
            maxSaving: 3_300_000,
            currentSpend: 0,
            currentSaving: 0,
            ineligibleReason: eligible ? nil : "테스트",
            curve: []
        )
    }

    private func card(credit: Int = 0, debit: Int = 0, market: Int = 0, transit: Int = 0) -> CardSpending {
        var c = CardSpending()
        c.credit = credit
        c.debit = debit
        c.market = market
        c.transit = transit
        return c
    }

    private func date(_ year: Int, _ month: Int, _ day: Int = 15) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    func testDecemberPutsEverythingInOneMonth() throws {
        let plan = try XCTUnwrap(MonthlyCardPlan.make(guide: guide(), card: card(), salary: 60_000_000, rates: TaxRules.year2026.card, taxYear: 2026, now: date(2026, 12, 11), calendar: calendar))
        XCTAssertEqual(plan.months, [.init(month: 12, credit: 15_000_000, debit: 10_000_000)])
    }

    func testCreditFillsEarlyMonthsThenDebit() throws {
        let plan = try XCTUnwrap(MonthlyCardPlan.make(guide: guide(), card: card(), salary: 60_000_000, rates: TaxRules.year2026.card, taxYear: 2026, now: date(2026, 10), calendar: calendar))
        XCTAssertEqual(plan.months, [
            .init(month: 10, credit: 8_340_000, debit: 0),
            .init(month: 11, credit: 6_660_000, debit: 1_670_000),
            .init(month: 12, credit: 0, debit: 8_330_000),
        ])
        XCTAssertEqual(plan.months.reduce(0) { $0 + $1.credit }, 15_000_000)
        XCTAssertEqual(plan.months.reduce(0) { $0 + $1.debit }, 10_000_000)
    }

    func testPastThresholdOnlyDebitIsLeft() throws {
        let plan = try XCTUnwrap(MonthlyCardPlan.make(guide: guide(), card: card(credit: 15_000_000, debit: 3_000_000), salary: 60_000_000, rates: TaxRules.year2026.card, taxYear: 2026, now: date(2026, 11), calendar: calendar))
        XCTAssertEqual(plan.creditLeft, 0)
        XCTAssertEqual(plan.debitLeft, 7_000_000)
        XCTAssertEqual(plan.months.map(\.credit), [0, 0])
        XCTAssertEqual(plan.months.map(\.debit), [3_500_000, 3_500_000])
    }

    func testCreditPastThresholdCountsHalf() throws {
        let plan = try XCTUnwrap(MonthlyCardPlan.make(guide: guide(), card: card(credit: 20_000_000), salary: 60_000_000, rates: TaxRules.year2026.card, taxYear: 2026, now: date(2026, 12), calendar: calendar))
        XCTAssertEqual(plan.creditLeft, 0)
        XCTAssertEqual(plan.debitLeft, 7_500_000)
    }

    func testTransitCountsTowardThreshold() throws {
        let plan = try XCTUnwrap(MonthlyCardPlan.make(guide: guide(), card: card(credit: 10_000_000, transit: 6_000_000), salary: 60_000_000, rates: TaxRules.year2026.card, taxYear: 2026, now: date(2026, 12), calendar: calendar))
        XCTAssertEqual(plan.creditLeft, 0)
        // 대중교통 above the threshold already fills the base limit: 400,000원 deducted = 1,333,333원 of 체크카드.
        XCTAssertEqual(plan.debitLeft, 8_666_667)
    }

    func testMarketSpendingCanFillBaseLimit() throws {
        let plan = try XCTUnwrap(MonthlyCardPlan.make(guide: guide(), card: card(credit: 15_000_000, debit: 8_000_000, market: 2_000_000), salary: 60_000_000, rates: TaxRules.year2026.card, taxYear: 2026, now: date(2026, 11), calendar: calendar))
        XCTAssertTrue(plan.isComplete)
    }

    func testFullBenefitReached() throws {
        let plan = try XCTUnwrap(MonthlyCardPlan.make(guide: guide(), card: card(credit: 15_000_000, debit: 12_000_000), salary: 60_000_000, rates: TaxRules.year2026.card, taxYear: 2026, now: date(2026, 11), calendar: calendar))
        XCTAssertTrue(plan.isComplete)
        XCTAssertTrue(plan.months.allSatisfy { $0.total == 0 })
    }

    func testNoPlanAfterYearOrWhenIneligible() {
        XCTAssertNil(MonthlyCardPlan.make(guide: guide(), card: card(), salary: 60_000_000, rates: TaxRules.year2026.card, taxYear: 2026, now: date(2027, 1), calendar: calendar))
        XCTAssertNil(MonthlyCardPlan.make(guide: guide(eligible: false), card: card(), salary: 60_000_000, rates: TaxRules.year2026.card, taxYear: 2026, now: date(2026, 11), calendar: calendar))
    }
}
