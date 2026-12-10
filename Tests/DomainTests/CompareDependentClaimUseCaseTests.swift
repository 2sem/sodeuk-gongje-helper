import Domain
import XCTest

final class CompareDependentClaimUseCaseTests: XCTestCase {
    let useCase = CompareDependentClaimUseCase()

    private func profile(salary: Int, parentAge: Int = 72) -> (TaxProfile, DependentInfo) {
        var p = TaxProfile()
        p.salary = salary
        let parent = DependentInfo(relation: .parent, age: parentAge)
        p.dependents = [parent]
        return (p, parent)
    }

    func testHigherEarnerShouldClaim() throws {
        let (p, parent) = profile(salary: 40_000_000)
        let result = try XCTUnwrap(useCase.execute(profile: p, dependentID: parent.id, otherSalary: 100_000_000, rules: .year2026))
        XCTAssertEqual(result.recommended, .other)
        XCTAssertGreaterThan(result.otherSaving, result.mySaving)
        XCTAssertGreaterThan(result.otherMarginalRate, result.myMarginalRate)
    }

    func testMySavingMatchesFamilyBadge() throws {
        let (p, parent) = profile(salary: 50_000_000)
        let result = try XCTUnwrap(useCase.execute(profile: p, dependentID: parent.id, otherSalary: 30_000_000, rules: .year2026))
        let badge = EstimateSpendingPlanUseCase().execute(profile: p, rules: .year2026).familyBenefits.first?.saving
        XCTAssertEqual(result.mySaving, badge)
        XCTAssertEqual(result.recommended, .me)
    }

    func testOtherWithNoTaxGetsNothing() throws {
        let (p, parent) = profile(salary: 50_000_000)
        let result = try XCTUnwrap(useCase.execute(profile: p, dependentID: parent.id, otherSalary: 10_000_000, rules: .year2026))
        XCTAssertEqual(result.otherSaving, 0)
        XCTAssertEqual(result.recommended, .me)
    }

    func testSameSalaryIsTie() throws {
        let (p, parent) = profile(salary: 50_000_000)
        let result = try XCTUnwrap(useCase.execute(profile: p, dependentID: parent.id, otherSalary: 50_000_000, rules: .year2026))
        XCTAssertNil(result.recommended)
        XCTAssertEqual(result.difference, 0)
    }

    func testUnknownDependentReturnsNil() {
        let (p, _) = profile(salary: 50_000_000)
        XCTAssertNil(useCase.execute(profile: p, dependentID: UUID(), otherSalary: 50_000_000, rules: .year2026))
    }
}
