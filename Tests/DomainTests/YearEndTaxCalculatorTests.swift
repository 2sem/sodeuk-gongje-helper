import XCTest
@testable import Domain

final class YearEndTaxCalculatorTests: XCTestCase {
    let calculator = YearEndTaxCalculator(rules: .year2026)

    private func profile(salary: Int, _ configure: (inout TaxProfile) -> Void = { _ in }) -> TaxProfile {
        var p = TaxProfile()
        p.salary = salary
        configure(&p)
        return p
    }

    func testSingleWorkerWithNothingElseUsesStandardCredit() {
        let result = calculator.calculate(profile(salary: 50_000_000))
        XCTAssertEqual(result.earnedIncomeDeduction, 12_250_000)
        XCTAssertEqual(result.earnedIncome, 37_750_000)
        XCTAssertEqual(result.taxBase, 36_250_000)
        XCTAssertEqual(result.calculatedTax, 4_177_500)
        XCTAssertEqual(result.amount(of: .earnedIncomeCredit), 660_000)
        XCTAssertTrue(result.usedStandardCredit)
        XCTAssertEqual(result.determinedTax, 3_387_500)
        XCTAssertEqual(result.localTax, 338_750)
    }

    func testEarnedIncomeDeductionCap() {
        let result = calculator.calculate(profile(salary: 500_000_000))
        XCTAssertEqual(result.earnedIncomeDeduction, 20_000_000)
    }

    func testEarnedIncomeCreditLimits() {
        let limits = TaxRules.year2026.earnedIncomeCredit
        XCTAssertEqual(limits.limit(forSalary: 30_000_000), 740_000)
        XCTAssertEqual(limits.limit(forSalary: 40_000_000), 684_000)
        XCTAssertEqual(limits.limit(forSalary: 60_000_000), 660_000)
        XCTAssertEqual(limits.limit(forSalary: 70_200_000), 560_000)
        XCTAssertEqual(limits.limit(forSalary: 100_000_000), 500_000)
        XCTAssertEqual(limits.limit(forSalary: 200_000_000), 200_000)
    }

    func testTaxBracketsMatchProgressiveDeductionTable() {
        let tax = TaxRules.year2026.incomeTax
        XCTAssertEqual(tax.apply(to: 14_000_000), 840_000)
        XCTAssertEqual(tax.apply(to: 50_000_000), 6_240_000)
        XCTAssertEqual(tax.apply(to: 88_000_000), 88_000_000 * 24 / 100 - 5_760_000)
        XCTAssertEqual(tax.apply(to: 150_000_000), 150_000_000 * 35 / 100 - 15_440_000)
        XCTAssertEqual(tax.apply(to: 2_000_000_000), 2_000_000_000 * 45 / 100 - 65_940_000)
    }

    func testCardDeductionBasic() {
        let p = profile(salary: 40_000_000) { $0.card.credit = 10_000_000; $0.card.debit = 5_000_000 }
        XCTAssertEqual(calculator.cardDeduction(p, salary: p.salary).amount, 1_500_000)
    }

    func testCardDeductionBelowThresholdIsZero() {
        let p = profile(salary: 40_000_000) { $0.card.debit = 9_000_000 }
        XCTAssertEqual(calculator.cardDeduction(p, salary: p.salary).amount, 0)
    }

    func testCardLimitGrowsWithChildren2026() {
        let p = profile(salary: 60_000_000) {
            $0.children = [ChildInfo(birthYear: 2010), ChildInfo(birthYear: 2012)]
            $0.card.debit = 30_000_000
        }
        let card = calculator.cardDeduction(p, salary: p.salary)
        XCTAssertEqual(card.baseLimit, 4_000_000)
        XCTAssertEqual(card.amount, 4_000_000)
    }

    func testCardExtraLimitForTransit() {
        let p = profile(salary: 60_000_000) { $0.card.debit = 30_000_000; $0.card.transit = 2_000_000 }
        XCTAssertEqual(calculator.cardDeduction(p, salary: p.salary).amount, 3_800_000)
    }

    func testCultureCountsAsCreditAboveSeventyMillion() {
        let p = profile(salary: 80_000_000) { $0.card.credit = 20_000_000; $0.card.culture = 10_000_000 }
        // 3,000만 × 15% − 2,000만 × 15% = 150만
        XCTAssertEqual(calculator.cardDeduction(p, salary: p.salary).amount, 1_500_000)
    }

    func testChildCreditAgeNineAndExcluded2017() {
        let p = profile(salary: 60_000_000) {
            $0.children = [
                ChildInfo(birthYear: 2016),
                ChildInfo(birthYear: 2017),
                ChildInfo(birthYear: 2018),
                ChildInfo(birthYear: 2010),
            ]
        }
        XCTAssertEqual(calculator.childCredit(p), 550_000)
    }

    func testChildCreditThreeOrMore() {
        let p = profile(salary: 60_000_000) {
            $0.children = [ChildInfo(birthYear: 2008), ChildInfo(birthYear: 2010), ChildInfo(birthYear: 2012)]
        }
        XCTAssertEqual(calculator.childCredit(p), 950_000)
    }

    func testBirthCreditByOrder() {
        let p = profile(salary: 60_000_000) {
            $0.children = [ChildInfo(birthYear: 2026, birthOrder: 2)]
        }
        XCTAssertEqual(calculator.birthCredit(p), 500_000)
    }

    func testHometownDonation2026Rates() {
        XCTAssertEqual(TaxRules.year2026.donation.hometown.apply(to: 200_000), 130_909)
        XCTAssertEqual(TaxRules.year2026.donation.hometown.apply(to: 300_000), 145_909)
    }

    func testMedicalThresholdConsumesGeneralFirst() {
        let p = profile(salary: 50_000_000) { $0.medicalGeneral = 1_000_000; $0.medicalSelfAndSpecial = 2_000_000 }
        XCTAssertEqual(calculator.medicalCredit(p, salary: p.salary), 225_000)
    }

    func testRentCredit() {
        let p = profile(salary: 50_000_000) { $0.monthlyRentPaid = 6_000_000 }
        XCTAssertEqual(calculator.rentCredit(p, salary: p.salary), 1_020_000)
        let high = profile(salary: 60_000_000) { $0.monthlyRentPaid = 12_000_000 }
        XCTAssertEqual(calculator.rentCredit(high, salary: high.salary), 1_500_000)
        let tooHigh = profile(salary: 90_000_000) { $0.monthlyRentPaid = 6_000_000 }
        XCTAssertEqual(calculator.rentCredit(tooHigh, salary: tooHigh.salary), 0)
    }

    func testPensionCredit() {
        let low = profile(salary: 50_000_000) { $0.pensionSavings = 7_000_000; $0.irp = 5_000_000 }
        XCTAssertEqual(calculator.pensionCredit(low, salary: low.salary), 1_350_000)
        let high = profile(salary: 80_000_000) { $0.irp = 9_000_000 }
        XCTAssertEqual(calculator.pensionCredit(high, salary: high.salary), 1_080_000)
    }

    func testEducationCaps() {
        let p = profile(salary: 60_000_000) {
            $0.selfEducation = 1_000_000
            $0.children = [
                ChildInfo(birthYear: 2019, schoolLevel: .school, educationExpense: 4_000_000),
                ChildInfo(birthYear: 2006, schoolLevel: .university, educationExpense: 10_000_000),
            ]
        }
        XCTAssertEqual(calculator.educationCredit(p), Int(Double(1_000_000 + 3_000_000 + 9_000_000) * 0.15))
    }

    func testSubscriptionAndLeaseCombinedCap() {
        let p = profile(salary: 50_000_000) { $0.subscriptionSavings = 3_000_000; $0.leaseLoanRepayment = 10_000_000 }
        let (housing, subscription) = calculator.housingDeductions(p, salary: p.salary)
        XCTAssertEqual(subscription, 1_200_000)
        XCTAssertEqual(housing, 2_800_000)
    }

    func testItemizedBeatsStandardWhenSpecialCreditsAreLarge() {
        let p = profile(salary: 50_000_000) { $0.monthlyRentPaid = 6_000_000 }
        let result = calculator.calculate(p)
        XCTAssertFalse(result.usedStandardCredit)
        XCTAssertEqual(result.amount(of: .rentCredit), 1_020_000)
    }

    func testCreditsNeverExceedCalculatedTax() {
        let p = profile(salary: 20_000_000) { $0.irp = 9_000_000; $0.monthlyRentPaid = 10_000_000 }
        let result = calculator.calculate(p)
        XCTAssertEqual(result.determinedTax, 0)
        XCTAssertLessThanOrEqual(result.totalTaxCredit, result.calculatedTax)
    }

    func testRefundIncludesLocalTax() {
        let p = profile(salary: 50_000_000) { $0.prepaidIncomeTax = 4_000_000 }
        let result = calculator.calculate(p)
        XCTAssertEqual(result.refund, 4_400_000 - (3_387_500 + 338_750))
    }

    func testPersonalDeductionsForFamily() {
        let p = profile(salary: 60_000_000) {
            $0.hasSpouseDeduction = true
            $0.children = [ChildInfo(birthYear: 2012, isDisabled: true)]
            $0.dependents = [DependentInfo(relation: .parent, age: 72), DependentInfo(relation: .parent, age: 55)]
        }
        XCTAssertEqual(calculator.personalBasic(p), 4 * 1_500_000)
        let earned = 60_000_000 - TaxRules.year2026.earnedIncomeDeduction.apply(to: 60_000_000)
        XCTAssertEqual(calculator.personalAdditional(p, earnedIncome: earned), 1_000_000 + 2_000_000)
    }

    func testGrowthFundDeductionSchedule() {
        XCTAssertEqual(TaxRules.year2026.growthFund.apply(to: 50_000_000), 16_000_000)
        XCTAssertEqual(TaxRules.year2026.growthFund.apply(to: 100_000_000), 18_000_000)
    }
}
