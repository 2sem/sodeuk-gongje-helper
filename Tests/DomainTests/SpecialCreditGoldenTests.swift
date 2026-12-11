import XCTest
@testable import Domain

/// Hand-computed from 소득세법 for a 6,000만원 single worker with 4대보험 (the 홈택스 golden base case).
/// Base: 과세표준 39,919,560 → 산출세액 4,727,934 − 근로소득세액공제 660,000 = 4,067,934.
/// Each case adds one item; amounts are what 홈택스 자동계산 should show for the same input.
final class SpecialCreditGoldenTests: XCTestCase {
    let calculator = YearEndTaxCalculator(rules: .year2026)
    let base = 4_067_934

    private func single60M(_ configure: (inout TaxProfile) -> Void) -> TaxResult {
        var p = TaxProfile()
        p.salary = 60_000_000
        p.nationalPension = 2_850_000
        p.healthInsurance = 2_440_440
        p.employmentInsurance = 540_000
        configure(&p)
        return calculator.calculate(p)
    }

    func testBaseCase() {
        XCTAssertEqual(single60M { _ in }.determinedTax, base)
    }

    /// 보장성보험 120만원 → 한도 100만원 × 12% = 120,000.
    func testInsurance() {
        XCTAssertEqual(single60M { $0.insurancePremium = 1_200_000 }.determinedTax, base - 120_000)
    }

    /// 일반 의료비 300만원 − 총급여 3% 180만원 = 120만원 × 15% = 180,000.
    func testMedicalGeneral() {
        XCTAssertEqual(single60M { $0.medicalGeneral = 3_000_000 }.determinedTax, base - 180_000)
    }

    /// 일반 1,000만원 (−180만원, 700만원 한도) + 본인 200만원 = 900만원 × 15% = 1,350,000.
    func testMedicalGeneralCapAndSelf() {
        let result = single60M { $0.medicalGeneral = 10_000_000; $0.medicalSelfAndSpecial = 2_000_000 }
        XCTAssertEqual(result.determinedTax, base - 1_350_000)
    }

    /// 난임시술비만 500만원: 3% 문턱을 난임에서 빼고 320만원 × 30% = 960,000.
    func testMedicalInfertilityOnly() {
        XCTAssertEqual(single60M { $0.medicalInfertility = 5_000_000 }.determinedTax, base - 960_000)
    }

    /// 본인 교육비 500만원 (한도 없음) × 15% = 750,000.
    func testSelfEducation() {
        XCTAssertEqual(single60M { $0.selfEducation = 5_000_000 }.determinedTax, base - 750_000)
    }

    /// 22세 대학생 자녀 등록금 900만원 × 15% = 1,350,000. 기본공제는 없지만 교육비는 나이 요건이 없어요.
    func testUniversityChildOverTwenty() {
        let result = single60M { $0.children = [ChildInfo(birthYear: 2004, schoolLevel: .university, educationExpense: 9_000_000)] }
        XCTAssertEqual(result.determinedTax, base - 1_350_000)
    }

    /// 월세 840만원, 총급여 5,500만원 초과 → 15% = 1,260,000.
    func testMonthlyRent() {
        XCTAssertEqual(single60M { $0.monthlyRentPaid = 8_400_000 }.determinedTax, base - 1_260_000)
    }

    /// 2026년 혼인신고 → 500,000.
    func testMarriage() {
        XCTAssertEqual(single60M { $0.marriedThisYear = true }.determinedTax, base - 500_000)
    }

    /// 2026년 첫째 출생: 기본공제 150만원 → 과세표준 38,419,560, 산출 4,502,934 − 660,000 − 출산 300,000 = 3,542,934.
    func testBirthOfFirstChild() {
        XCTAssertEqual(single60M { $0.children = [ChildInfo(birthYear: 2026)] }.determinedTax, 3_542_934)
    }

    /// 무주택 세대주 전세대출 원리금 500만원 × 40% = 200만원 공제 → 과세표준 37,919,560, 산출 4,427,934 − 660,000 = 3,767,934.
    func testLeaseLoanRepayment() {
        XCTAssertEqual(single60M { $0.leaseLoanRepayment = 5_000_000 }.determinedTax, 3_767_934)
    }
}
