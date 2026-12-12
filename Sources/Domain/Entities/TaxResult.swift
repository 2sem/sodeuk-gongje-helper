import Foundation

public enum DeductionKind: String, Codable, CaseIterable, Sendable {
    // 소득공제
    case personalBasic
    case personalAdditional
    case nationalPension
    case socialInsurance
    case housingFund
    case subscription
    case card
    case growthFund
    // 세액공제
    case earnedIncomeCredit
    case childCredit
    case birthCredit
    case marriageCredit
    case pensionCredit
    case insuranceCredit
    case medicalCredit
    case educationCredit
    case donationCredit
    case hometownCredit
    case politicalCredit
    case rentCredit
    case standardCredit
}

public struct LineItem: Equatable, Sendable, Identifiable {
    public var kind: DeductionKind
    public var amount: Int
    public var id: DeductionKind { kind }

    public init(kind: DeductionKind, amount: Int) {
        self.kind = kind
        self.amount = amount
    }
}

public struct TaxResult: Equatable, Sendable {
    public var taxYear: Int
    public var salary: Int
    public var earnedIncomeDeduction: Int
    public var earnedIncome: Int
    public var incomeDeductions: [LineItem]
    public var taxBase: Int
    public var calculatedTax: Int
    public var taxCredits: [LineItem]
    public var determinedTax: Int
    public var localTax: Int
    public var prepaidIncomeTax: Int
    /// `prepaidIncomeTax` came from 간이세액표, not the user's pay slips.
    public var isPrepaidEstimated: Bool
    public var usedStandardCredit: Bool
    /// Marginal income-tax rate at the current tax base (지방소득세 제외).
    public var marginalRate: Double
    /// 카드 공제 최저사용금액(총급여 25%)
    public var cardThreshold: Int
    /// 카드 기본공제 한도
    public var cardBaseLimit: Int

    public var totalIncomeDeduction: Int { incomeDeductions.reduce(0) { $0 + $1.amount } }
    public var totalTaxCredit: Int { taxCredits.reduce(0) { $0 + $1.amount } }

    /// 지방소득세 포함 총 부담 세액
    public var totalTax: Int { determinedTax + localTax }

    /// 양수: 환급, 음수: 추가 납부 (지방소득세 포함). 홈택스처럼 소득세·지방소득세 차액을 각각 10원 미만 버려요.
    public var refund: Int {
        let prepaidLocal = Int((Double(prepaidIncomeTax) * 0.1).rounded(.down))
        func truncateToTen(_ value: Int) -> Int { value / 10 * 10 }
        return truncateToTen(prepaidIncomeTax - determinedTax) + truncateToTen(prepaidLocal - localTax)
    }

    public var effectiveRate: Double {
        guard salary > 0 else { return 0 }
        return Double(totalTax) / Double(salary)
    }

    public func amount(of kind: DeductionKind) -> Int {
        (incomeDeductions + taxCredits).first { $0.kind == kind }?.amount ?? 0
    }
}
