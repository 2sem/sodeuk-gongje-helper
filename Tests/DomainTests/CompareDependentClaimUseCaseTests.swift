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

    func testOtherWithManyDeductionsHasNoTaxLeft() throws {
        var (p, parent) = profile(salary: 50_000_000)
        parent.otherClaimantDependents = 4
        parent.otherClaimantPension = 9_000_000
        p.dependents = [parent]
        let result = try XCTUnwrap(useCase.execute(profile: p, dependentID: parent.id, otherSalary: 30_000_000, rules: .year2026))
        XCTAssertEqual(result.otherTaxBefore, 0)
        XCTAssertEqual(result.otherSaving, 0)
        XCTAssertEqual(result.recommended, .me)
    }

    func testOtherDeductionsLowerTheirSaving() throws {
        let (plain, parent) = profile(salary: 40_000_000)
        let before = try XCTUnwrap(useCase.execute(profile: plain, dependentID: parent.id, otherSalary: 45_000_000, rules: .year2026))
        var busy = parent
        busy.otherClaimantDependents = 2
        busy.otherClaimantCard = 20_000_000
        var p = plain
        p.dependents = [busy]
        let after = try XCTUnwrap(useCase.execute(profile: p, dependentID: busy.id, otherSalary: 45_000_000, rules: .year2026))
        XCTAssertLessThan(after.otherTaxBefore, before.otherTaxBefore)
        XCTAssertLessThanOrEqual(after.otherSaving, before.otherSaving)
        XCTAssertEqual(after.mySaving, before.mySaving)
    }

    func testMedicalMovesWithTheClaim() throws {
        let (plain, parent) = profile(salary: 40_000_000)
        let without = try XCTUnwrap(useCase.execute(profile: plain, dependentID: parent.id, otherSalary: 100_000_000, rules: .year2026))
        var sick = parent
        sick.medicalExpense = 5_000_000
        var p = plain
        p.dependents = [sick]
        let with = try XCTUnwrap(useCase.execute(profile: p, dependentID: sick.id, otherSalary: 100_000_000, rules: .year2026))
        // 72세 부모님 의료비는 한도 없이 (500만 − 총급여 3%) × 16.5%: 나는 627,000원, 상대는 330,000원이 더해져요.
        XCTAssertGreaterThan(with.mySaving, without.mySaving + 500_000)
        XCTAssertEqual(with.otherSaving, without.otherSaving + 330_000)
    }

    func testParentMedicalCountsOnTopOfMyOwnMedical() throws {
        func saving(parentMedical: Int) throws -> Int {
            var p = TaxProfile()
            p.salary = 50_000_000
            p.medicalGeneral = 2_000_000
            let parent = DependentInfo(relation: .parent, age: 70, otherClaimantSalary: 30_000_000, medicalExpense: parentMedical)
            p.dependents = [parent]
            let result = try XCTUnwrap(CompareDependentClaimUseCase().execute(
                profile: p, dependentID: parent.id, otherSalary: 30_000_000, rules: .year2026
            ))
            return result.mySaving
        }
        XCTAssertEqual(try saving(parentMedical: 1_000_000), try saving(parentMedical: 0) + 165_000)
    }
}
