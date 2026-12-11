import XCTest
@testable import Domain

/// Cases entered into 홈택스 「(모의계산) 연말정산 자동계산」 2026년 귀속 (no login), screens dated 2026-10-20.
/// Source: https://sdongdong.tistory.com (국세청 연말정산 자동계산 사용법, 2026년 귀속)
final class HometaxGoldenTests: XCTestCase {
    let calculator = YearEndTaxCalculator(rules: .year2026)

    private func single60M(_ configure: (inout TaxProfile) -> Void = { _ in }) -> TaxProfile {
        var p = TaxProfile()
        p.salary = 60_000_000
        p.prepaidIncomeTax = 4_025_640
        configure(&p)
        return p
    }

    private func withInsurance(_ p: inout TaxProfile) {
        p.nationalPension = 2_850_000
        p.healthInsurance = 2_440_440
        p.employmentInsurance = 540_000
    }

    func testSalaryOnly() {
        XCTAssertEqual(calculator.calculate(single60M()).determinedTax, 4_812_500)
    }

    func testWithSocialInsurance() {
        let result = calculator.calculate(single60M(withInsurance))
        XCTAssertEqual(result.determinedTax, 4_067_934)
        XCTAssertFalse(result.usedStandardCredit, "건강·고용보험 특별소득공제가 표준세액공제보다 유리해요")
    }

    func testWithCardAndPensionAccounts() {
        let result = calculator.calculate(single60M { p in
            withInsurance(&p)
            p.card.credit = 15_000_000
            p.card.debit = 10_000_000
            p.irp = 3_000_000
            p.pensionSavings = 6_000_000
        })
        XCTAssertEqual(result.determinedTax, 2_537_934)
        // 예상 환급세액 1,487,700원 + 지방소득세 148,770원
        XCTAssertEqual(result.refund, 1_487_700 + 148_770)
    }
}
