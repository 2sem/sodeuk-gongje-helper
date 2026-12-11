@testable import Domain
import XCTest

final class CoupleSplitUseCaseTests: XCTestCase {
    private let useCase = CoupleSplitUseCase()
    private let rules = TaxRules.year2026

    private func profile(_ salary: Int, _ configure: (inout TaxProfile) -> Void = { _ in }) -> TaxProfile {
        var p = TaxProfile()
        p.salary = salary
        p.isMarried = true
        configure(&p)
        return p
    }

    func testNoSpouseSalaryReturnsNil() {
        XCTAssertNil(useCase.execute(profile: profile(50_000_000), spouseSalary: 0, rules: rules))
    }

    func testNothingToSplitKeepsEverythingOnMe() throws {
        let result = try XCTUnwrap(useCase.execute(profile: profile(50_000_000), spouseSalary: 40_000_000, rules: rules))
        XCTAssertEqual(result.saving, 0)
        XCTAssertEqual(result.medical, .me)
        XCTAssertEqual(result.children, .me)
    }

    func testMedicalGoesToLowerEarner() throws {
        let p = profile(80_000_000) { $0.medicalGeneral = 3_000_000 }
        let result = try XCTUnwrap(useCase.execute(profile: p, spouseSalary: 30_000_000, rules: rules))
        XCTAssertEqual(result.medical, .spouse)
        XCTAssertGreaterThan(result.saving, 0)
    }

    func testChildrenGoToHigherEarner() throws {
        let p = profile(30_000_000) {
            $0.children = [ChildInfo(birthYear: 2016, birthOrder: 1), ChildInfo(birthYear: 2018, birthOrder: 2)]
        }
        let result = try XCTUnwrap(useCase.execute(profile: p, spouseSalary: 100_000_000, rules: rules))
        XCTAssertEqual(result.children, .spouse)
        XCTAssertGreaterThan(result.saving, 0)
    }

    func testCardMovesToSpouseWithLowerThreshold() throws {
        let p = profile(100_000_000) { $0.card.credit = 20_000_000 }
        let result = try XCTUnwrap(useCase.execute(profile: p, spouseSalary: 40_000_000, rules: rules))
        XCTAssertGreaterThan(result.spouseCard, 0)
        XCTAssertEqual(result.myCard + result.spouseCard, 20_000_000)
        XCTAssertGreaterThan(result.saving, 0)
    }

    func testChildMedicalFollowsChildren() throws {
        let p = profile(30_000_000) {
            $0.medicalGeneral = 3_000_000
            $0.children = [ChildInfo(birthYear: 2016, birthOrder: 1)]
        }
        let result = try XCTUnwrap(useCase.execute(profile: p, spouseSalary: 100_000_000, rules: rules))
        XCTAssertEqual(result.medical, result.children)
    }

    func testPrematureMedicalMovesWithChildren() throws {
        var withBills = profile(30_000_000) {
            $0.children = [ChildInfo(birthYear: 2016, birthOrder: 1)]
        }
        let without = try XCTUnwrap(useCase.execute(profile: withBills, spouseSalary: 100_000_000, rules: rules))
        withBills.medicalPremature = 5_000_000
        let with = try XCTUnwrap(useCase.execute(profile: withBills, spouseSalary: 100_000_000, rules: rules))
        XCTAssertEqual(with.children, .spouse)
        XCTAssertGreaterThan(without.bestTax - with.bestTax, 0)
    }

    func testYoungChildSpecialMedicalKeepsChildrenWithMe() throws {
        let p = profile(30_000_000) {
            $0.medicalSelfAndSpecial = 2_000_000
            $0.children = [ChildInfo(birthYear: 2023, birthOrder: 1)]
        }
        XCTAssertFalse(useCase.canMoveChildren(p, rules: rules))
        let result = try XCTUnwrap(useCase.execute(profile: p, spouseSalary: 100_000_000, rules: rules))
        XCTAssertEqual(result.children, .me)
    }

    func testSelfMedicalStaysWithMe() throws {
        let p = profile(80_000_000) { $0.medicalSelfAndSpecial = 5_000_000 }
        let result = try XCTUnwrap(useCase.execute(profile: p, spouseSalary: 30_000_000, rules: rules))
        XCTAssertEqual(result.medical, .me)
        XCTAssertEqual(result.saving, 0)
    }

    func testBestIsNeverWorseThanAllOnMe() throws {
        let p = profile(55_000_000) {
            $0.card.credit = 15_000_000
            $0.card.debit = 5_000_000
            $0.medicalGeneral = 2_000_000
            $0.children = [ChildInfo(birthYear: 2015, birthOrder: 1)]
        }
        let result = try XCTUnwrap(useCase.execute(profile: p, spouseSalary: 45_000_000, rules: rules))
        XCTAssertLessThanOrEqual(result.bestTax, result.allMeTax)
    }
}
