import XCTest
@testable import Domain

final class EstimateSpendingPlanUseCaseTests: XCTestCase {
    let useCase = EstimateSpendingPlanUseCase()

    func plan(salary: Int) -> SpendingPlan {
        var p = TaxProfile()
        p.salary = salary
        return useCase.execute(profile: p, rules: .year2026)
    }

    func testEmptySalaryHasNoGuides() {
        XCTAssertTrue(useCase.execute(profile: TaxProfile(), rules: .year2026).guides.isEmpty)
    }

    func testCardStartsAfterQuarterOfSalary() throws {
        let card = try XCTUnwrap(plan(salary: 50_000_000).guides.first { $0.kind == .card })
        // 문턱 1,250만원을 넘어야 공제가 시작돼요.
        XCTAssertEqual(card.startsAfter, 12_500_000, accuracy: 10_000)
        // 기본 한도 300만원 ÷ 체크카드 30% = 1,000만원 더.
        XCTAssertEqual(card.fullBenefitAt, 22_500_000, accuracy: 10_000)
        XCTAssertGreaterThan(card.maxSaving, 0)
    }

    func testPensionFullBenefitAtNineMillion() throws {
        let pension = try XCTUnwrap(plan(salary: 50_000_000).guides.first { $0.kind == .pension })
        XCTAssertEqual(pension.startsAfter, 0)
        XCTAssertEqual(pension.fullBenefitAt, 9_000_000)
        XCTAssertEqual(pension.maxSaving, 1_485_000)
    }

    func testHometownFirstHundredThousandIsAlmostFree() throws {
        let hometown = try XCTUnwrap(plan(salary: 50_000_000).guides.first { $0.kind == .hometown })
        XCTAssertEqual(hometown.fullBenefitAt, 200_000)
        XCTAssertEqual(hometown.curve.first { $0.spend >= 100_000 }.map { $0.saving } ?? 0, 99_999, accuracy: 10_000)
    }

    func testMedicalStartsAfterThreePercent() throws {
        var p = TaxProfile()
        p.salary = 50_000_000
        p.hometownDonation = 0
        let medical = try XCTUnwrap(useCase.execute(profile: p, rules: .year2026).guides.first { $0.kind == .medical })
        XCTAssertGreaterThanOrEqual(medical.startsAfter, 1_500_000)
    }

    func testSelfAndSpecialMedicalHasNoCap() throws {
        let guides = plan(salary: 100_000_000).guides
        let general = try XCTUnwrap(guides.first { $0.kind == .medical })
        let special = try XCTUnwrap(guides.first { $0.kind == .medicalSelf })
        XCTAssertEqual(special.startsAfter, 3_000_000, accuracy: 10_000)
        // 일반 의료비는 700만원 한도에서 멈추지만, 본인·65세 이상·장애인 의료비는 계속 공제돼요.
        XCTAssertEqual(general.fullBenefitAt, 10_000_000, accuracy: 10_000)
        XCTAssertGreaterThan(special.fullBenefitAt, general.fullBenefitAt)
        XCTAssertGreaterThan(special.maxSaving, general.maxSaving)
    }

    func testMedicalCurrentSpendIsSplitByKind() throws {
        var p = TaxProfile()
        p.salary = 50_000_000
        p.medicalSelfAndSpecial = 5_000_000
        let guides = useCase.execute(profile: p, rules: .year2026).guides
        XCTAssertEqual(try XCTUnwrap(guides.first { $0.kind == .medicalSelf }).currentSpend, 5_000_000)
        XCTAssertEqual(try XCTUnwrap(guides.first { $0.kind == .medical }).currentSpend, 0)
    }

    func testRentIneligibleAboveSalaryLimit() throws {
        let rent = try XCTUnwrap(plan(salary: 90_000_000).guides.first { $0.kind == .rent })
        XCTAssertFalse(rent.isEligible)
        XCTAssertNotNil(rent.ineligibleReason)
    }

    func testCombinedSavingNeverExceedsBaseTax() {
        for salary in [20_000_000, 35_000_000, 50_000_000, 80_000_000, 150_000_000] {
            let plan = plan(salary: salary)
            XCTAssertLessThanOrEqual(plan.combinedSaving, plan.baseTax, "salary \(salary)")
            XCTAssertGreaterThan(plan.combinedSaving, 0, "salary \(salary)")
        }
    }

    func testCombinedPlanOnlyIncludesPlannableItems() {
        let plan = plan(salary: 50_000_000)
        let expected = plan.guides.filter { $0.isEligible && $0.isPlannable }.reduce(0) { $0 + $1.fullBenefitAt }
        XCTAssertEqual(plan.combinedSpend, expected)
        XCTAssertLessThan(plan.combinedSaving, plan.baseTax)
        XCTAssertEqual(plan.combinedSavingsPortion, 9_000_000 + 3_000_000)
    }

    func testLowSalaryHasNoTaxToRecover() {
        let plan = plan(salary: 12_000_000)
        XCTAssertTrue(plan.guides.allSatisfy { !$0.isEligible })
    }

    func testCurrentProgressReflectsEnteredAmount() throws {
        var p = TaxProfile()
        p.salary = 50_000_000
        p.pensionSavings = 3_000_000
        let pension = try XCTUnwrap(useCase.execute(profile: p, rules: .year2026).guides.first { $0.kind == .pension })
        XCTAssertEqual(pension.currentSpend, 3_000_000)
        XCTAssertEqual(pension.remainingSpend, 6_000_000)
        XCTAssertEqual(pension.currentSaving, 495_000)
    }

    func testEligibleGuidesSortedByReturnRate() {
        let guides = plan(salary: 50_000_000).guides.filter(\.isEligible)
        XCTAssertEqual(guides.map(\.returnRate), guides.map(\.returnRate).sorted(by: >))
        XCTAssertEqual(guides.first?.kind, .political)
    }
}

private func XCTAssertEqual(_ a: Int, _ b: Int, accuracy: Int, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertLessThanOrEqual(abs(a - b), accuracy, "\(a) vs \(b) \(message)", file: file, line: line)
}

final class FamilyBenefitTests: XCTestCase {
    let useCase = EstimateSpendingPlanUseCase()

    func testElderlyParentGetsBasicAndElderlyDeduction() throws {
        var p = TaxProfile()
        p.salary = 50_000_000
        p.dependents = [DependentInfo(relation: .parent, age: 72)]
        let benefit = try XCTUnwrap(useCase.execute(profile: p, rules: .year2026).familyBenefits.first)
        XCTAssertNil(benefit.ineligibleReason)
        // 기본 150만 + 경로 100만 = 250만 소득공제 × 15% × 1.1
        XCTAssertEqual(Double(benefit.saving), 412_500, accuracy: 1_000)
    }

    func testYoungParentAndAdultSiblingAreNotEligible() {
        var p = TaxProfile()
        p.salary = 50_000_000
        p.dependents = [DependentInfo(relation: .parent, age: 55), DependentInfo(relation: .sibling, age: 25)]
        let benefits = useCase.execute(profile: p, rules: .year2026).familyBenefits
        XCTAssertEqual(benefits.count, 2)
        XCTAssertTrue(benefits.allSatisfy { $0.saving == 0 && $0.ineligibleReason != nil })
    }

    func testDisabledSiblingIsEligibleAtAnyAge() throws {
        var p = TaxProfile()
        p.salary = 50_000_000
        p.dependents = [DependentInfo(relation: .sibling, age: 40, isDisabled: true)]
        let benefit = try XCTUnwrap(useCase.execute(profile: p, rules: .year2026).familyBenefits.first)
        XCTAssertNil(benefit.ineligibleReason)
        XCTAssertGreaterThan(benefit.saving, 0)
    }

    func testChildIncludesChildTaxCredit() throws {
        var p = TaxProfile()
        p.salary = 50_000_000
        p.children = [ChildInfo(birthYear: 2014)]
        let benefit = try XCTUnwrap(useCase.execute(profile: p, rules: .year2026).familyBenefits.first)
        // 기본공제 150만 × 15% + 자녀세액공제 25만, 지방세 포함
        XCTAssertEqual(Double(benefit.saving), (225_000 + 250_000) * 1.1, accuracy: 1_000)
    }

    func testRentNeedsRentingSituation() throws {
        var p = TaxProfile()
        p.salary = 50_000_000
        let notRenting = try XCTUnwrap(useCase.execute(profile: p, rules: .year2026).guides.first { $0.kind == .rent })
        XCTAssertFalse(notRenting.isEligible)
        p.isRenting = true
        let renting = try XCTUnwrap(useCase.execute(profile: p, rules: .year2026).guides.first { $0.kind == .rent })
        XCTAssertTrue(renting.isEligible)
    }

    func testSubscriptionNeedsHomelessHouseholdHead() throws {
        var p = TaxProfile()
        p.salary = 50_000_000
        p.isHouseholdHead = false
        let guide = try XCTUnwrap(useCase.execute(profile: p, rules: .year2026).guides.first { $0.kind == .subscription })
        XCTAssertFalse(guide.isEligible)
    }

    func testFilledAndRemainingBenefit() {
        var base = TaxProfile()
        base.salary = 50_000_000
        let empty = useCase.execute(profile: base, rules: .year2026)
        XCTAssertEqual(empty.combinedCurrentSaving, 0)
        XCTAssertEqual(empty.combinedRemainingSaving, empty.combinedSaving)

        var p = TaxProfile()
        p.salary = 50_000_000
        useCase.apply(.pension, amount: 9_000_000, to: &p, rules: .year2026)
        let filled = useCase.execute(profile: p, rules: .year2026)
        XCTAssertEqual(filled.combinedCurrentSpend, 9_000_000)
        XCTAssertEqual(filled.combinedCurrentSaving, 1_485_000)
        XCTAssertEqual(filled.combinedSaving, empty.combinedSaving)
        XCTAssertEqual(filled.combinedRemainingSaving, empty.combinedSaving - 1_485_000)
    }
}
