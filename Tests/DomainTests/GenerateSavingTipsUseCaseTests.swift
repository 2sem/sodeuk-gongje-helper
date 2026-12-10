import XCTest
@testable import Domain

final class GenerateSavingTipsUseCaseTests: XCTestCase {
    let useCase = GenerateSavingTipsUseCase()

    func testEmptyProfileHasNoTips() {
        XCTAssertTrue(useCase.execute(profile: TaxProfile(), rules: .year2026).isEmpty)
    }

    func testPensionTipIsPricedByRecalculation() {
        var p = TaxProfile()
        p.salary = 50_000_000
        let tips = useCase.execute(profile: p, rules: .year2026)
        let pension = tips.first { $0.kind == .pension }
        // 900만 × 15% = 135만 + 지방세 13.5만
        XCTAssertEqual(pension?.estimatedSaving, 1_485_000)
        XCTAssertEqual(tips.first?.kind, .pension, "Tips are sorted by saving")
    }

    func testZeroTaxShowsOnlyNoTaxTip() {
        var p = TaxProfile()
        p.salary = 12_000_000
        let tips = useCase.execute(profile: p, rules: .year2026)
        XCTAssertEqual(tips.map(\.kind), [.noTaxLeft])
    }

    func testDebitTipAfterThreshold() {
        var p = TaxProfile()
        p.salary = 40_000_000
        p.card.credit = 12_000_000
        let tips = useCase.execute(profile: p, rules: .year2026)
        let debit = tips.first { $0.kind == .cardDebit }
        XCTAssertNotNil(debit)
        XCTAssertGreaterThan(debit?.estimatedSaving ?? 0, 0)
    }

    func testDaysLeft() {
        let calendar = Calendar(identifier: .gregorian)
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10))!
        XCTAssertEqual(TaxCalendar.daysLeft(in: 2026, now: date, calendar: calendar), 21)
        XCTAssertEqual(TaxCalendar.targetTaxYear(now: date, calendar: calendar), 2026)
        let feb = calendar.date(from: DateComponents(year: 2027, month: 2, day: 1))!
        XCTAssertEqual(TaxCalendar.targetTaxYear(now: feb, calendar: calendar), 2026)
    }
}
