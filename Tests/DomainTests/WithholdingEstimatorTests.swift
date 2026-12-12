import XCTest
@testable import Domain

/// Expected values are copied from 소득세법 시행령 [별표 2] 근로소득 간이세액표 (2026. 2. 27. 개정).
final class WithholdingEstimatorTests: XCTestCase {
    let calculator = YearEndTaxCalculator(rules: .year2026)

    private func assertTable(_ monthly: Int, _ expected: [Int], file: StaticString = #filePath, line: UInt = #line) {
        for (i, value) in expected.enumerated() {
            XCTAssertEqual(calculator.monthlyWithholding(monthlySalary: monthly, family: i + 1), value, "월급여 \(monthly), 가족 \(i + 1)명", file: file, line: line)
        }
    }

    func testMatchesOfficialTableRows() {
        assertTable(2_030_000, [20_490, 15_370, 7_190, 3_820])
        assertTable(3_300_000, [102_770, 82_520, 46_720, 36_580])
        assertTable(4_165_000, [217_320, 189_190, 129_150, 110_400])
        assertTable(5_000_000, [335_470, 306_710, 237_850, 219_100])
        assertTable(5_840_000, [470_380, 441_000, 372_100, 353_350])
        assertTable(7_510_000, [846_100, 797_090, 662_950, 632_950])
        assertTable(9_919_999, [1_476_690, 1_401_010, 1_181_180, 1_151_180])
        assertTable(10_000_000, [1_507_400, 1_431_570, 1_200_840, 1_170_840])
    }

    func testLargeFamilies() {
        XCTAssertEqual((5...11).map { calculator.monthlyWithholding(monthlySalary: 5_000_000, family: $0) },
                       [200_350, 181_600, 162_850, 144_100, 125_350, 106_600, 87_850])
        XCTAssertEqual((5...11).map { calculator.monthlyWithholding(monthlySalary: 7_500_000, family: $0) },
                       [602_950, 572_950, 542_950, 512_950, 482_950, 462_470, 443_720])
        XCTAssertEqual(calculator.monthlyWithholding(monthlySalary: 2_060_000, family: 5), 1_040)
        // 소액부징수: 1,000원 미만은 떼지 않아요.
        XCTAssertEqual(calculator.monthlyWithholding(monthlySalary: 2_050_000, family: 5), 0)
    }

    func testLowSalaryHasNoWithholding() {
        XCTAssertEqual(calculator.monthlyWithholding(monthlySalary: 1_000_000, family: 1), 0)
        XCTAssertEqual(calculator.estimatedPrepaidIncomeTax(TaxProfile()), 0)
    }

    func testChildrenAgedEightToTwentyReduceTax() {
        XCTAssertEqual(calculator.monthlyWithholding(monthlySalary: 5_000_000, family: 4, children: 1), 219_100 - 20_830)
        XCTAssertEqual(calculator.monthlyWithholding(monthlySalary: 5_000_000, family: 4, children: 2), 219_100 - 45_830)
        XCTAssertEqual(calculator.monthlyWithholding(monthlySalary: 5_000_000, family: 5, children: 3), max(0, calculator.monthlyWithholding(monthlySalary: 5_000_000, family: 5) - 45_830 - 33_330))
        XCTAssertEqual(calculator.monthlyWithholding(monthlySalary: 2_030_000, family: 4, children: 2), 0)
    }

    func testHighSalaryFormula() {
        // 10,000천원 세액 + 1,397,000 + (15,000천 - 14,000천) × 98% × 38%
        XCTAssertEqual(calculator.monthlyWithholding(monthlySalary: 15_000_000, family: 1), 1_507_400 + 1_397_000 + 372_400)
        XCTAssertEqual(calculator.monthlyWithholding(monthlySalary: 10_010_000, family: 1), 1_507_400 + 25_000 + 3_430)
    }

    func testProfileUsesFamilyAndChildAges() {
        var p = TaxProfile()
        p.salary = 60_000_000
        XCTAssertEqual(calculator.estimatedPrepaidIncomeTax(p), 335_470 * 12)

        p.isMarried = true
        p.hasSpouseDeduction = true
        p.children = [ChildInfo(birthYear: 2014), ChildInfo(birthYear: 2022)]
        XCTAssertEqual(calculator.withholdingFamilyCount(p), 4)
        XCTAssertEqual(calculator.withholdingChildCount(p), 1)
        XCTAssertEqual(calculator.estimatedPrepaidIncomeTax(p), (219_100 - 20_830) * 12)
    }

    func testCalculatorUsesEstimateUntilUserEntersPayslipAmount() {
        var p = TaxProfile()
        p.salary = 60_000_000
        var result = calculator.calculate(p)
        XCTAssertTrue(result.isPrepaidEstimated)
        XCTAssertEqual(result.prepaidIncomeTax, 335_470 * 12)

        p.prepaidIncomeTax = 3_000_000
        result = calculator.calculate(p)
        XCTAssertFalse(result.isPrepaidEstimated)
        XCTAssertEqual(result.prepaidIncomeTax, 3_000_000)

        p.prepaidIncomeTax = 0
        p.prepaidTaxSource = .payslip
        result = calculator.calculate(p)
        XCTAssertFalse(result.isPrepaidEstimated)
        XCTAssertEqual(result.prepaidIncomeTax, 0)

        p.prepaidIncomeTax = 3_000_000
        p.prepaidTaxSource = .estimate
        XCTAssertTrue(calculator.calculate(p).isPrepaidEstimated)
    }

    func testOldSavedProfileWithoutSourceStillDecodes() throws {
        var p = TaxProfile()
        p.salary = 40_000_000
        p.prepaidIncomeTax = 1_000_000
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(p)) as! [String: Any]
        json.removeValue(forKey: "prepaidTaxSource")
        let decoded = try JSONDecoder().decode(TaxProfile.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(decoded.prepaidTaxSource)
        XCTAssertEqual(decoded.effectivePrepaidTaxSource, .payslip)
    }

    func testRemoteRulesWithoutWithholdingFallBackToBundledTable() throws {
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(TaxRules.year2026)) as! [String: Any]
        json.removeValue(forKey: "withholding")
        let rules = try JSONDecoder().decode(TaxRules.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(rules.withholding)
        XCTAssertEqual(YearEndTaxCalculator(rules: rules).monthlyWithholding(monthlySalary: 5_000_000, family: 1), 335_470)
    }
}
