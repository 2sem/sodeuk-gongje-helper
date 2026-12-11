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

final class NewTaxYearTests: XCTestCase {
    func testCarriedOverKeepsFamilyAndClearsSpending() {
        var p = TaxProfile()
        p.salary = 50_000_000
        p.marriedThisYear = true
        p.hasSpouseDeduction = true
        p.children = [ChildInfo(birthYear: 2015)]
        p.children[0].educationExpense = 1_000_000
        p.dependents = [DependentInfo(relation: .parent, age: 64)]
        p.isRenting = true
        p.card.credit = 10_000_000
        p.pensionSavings = 6_000_000
        p.monthlyRentPaid = 6_000_000
        p.prepaidIncomeTax = 2_000_000

        let next = p.carriedOver()
        XCTAssertEqual(next.salary, 50_000_000)
        XCTAssertTrue(next.isMarried)
        XCTAssertFalse(next.marriedThisYear)
        XCTAssertTrue(next.hasSpouseDeduction)
        XCTAssertEqual(next.children.map(\.birthYear), [2015])
        XCTAssertEqual(next.children[0].educationExpense, 0)
        XCTAssertEqual(next.dependents[0].age, 65)
        XCTAssertEqual(next.dependents[0].id, p.dependents[0].id)
        XCTAssertTrue(next.isRenting)
        XCTAssertEqual(next.card, CardSpending())
        XCTAssertEqual(next.pensionSavings, 0)
        XCTAssertEqual(next.monthlyRentPaid, 0)
        XCTAssertEqual(next.prepaidIncomeTax, 0)
    }

    func testSettlementPeriodHasNoDaysLeft() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        let january = calendar.date(from: DateComponents(year: 2027, month: 1, day: 20))!
        XCTAssertEqual(TaxCalendar.targetTaxYear(now: january, calendar: calendar), 2026)
        XCTAssertNil(TaxCalendar.daysLeft(in: 2026, now: january, calendar: calendar))
        let march = calendar.date(from: DateComponents(year: 2027, month: 3, day: 2))!
        XCTAssertEqual(TaxCalendar.targetTaxYear(now: march, calendar: calendar), 2027)
    }
}
