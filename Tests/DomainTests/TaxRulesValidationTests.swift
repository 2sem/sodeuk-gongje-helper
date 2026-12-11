import XCTest
@testable import Domain

final class TaxRulesValidationTests: XCTestCase {
    func testBundledRulesAreValid() {
        XCTAssertEqual(TaxRules.year2026.validationProblems, [])
    }

    func testPercentInsteadOfFractionIsRejected() {
        var rules = TaxRules.year2026
        rules.medical.rate = 15
        XCTAssertEqual(rules.validationProblems, ["rules.medical.rate = 15.0"])
    }

    func testNegativeAmountIsRejected() {
        var rules = TaxRules.year2026
        rules.pension.savingsCap = -1
        XCTAssertFalse(rules.validationProblems.isEmpty)
    }

    func testScheduleOrderIsChecked() {
        var rules = TaxRules.year2026
        rules.incomeTax.tiers.swapAt(0, 1)
        XCTAssertTrue(rules.validationProblems.contains("rules.incomeTax tiers not ascending"))
        rules = .year2026
        rules.growthFund.tiers[0].upTo = nil
        XCTAssertTrue(rules.validationProblems.contains("rules.growthFund open tier before last"))
    }

    func testNewerSchemaIsRejected() {
        var rules = TaxRules.year2026
        rules.schemaVersion = TaxRules.supportedSchemaVersion
        XCTAssertEqual(rules.validationProblems, [])
        rules.schemaVersion = TaxRules.supportedSchemaVersion + 1
        XCTAssertEqual(rules.validationProblems.count, 1)
    }
}
