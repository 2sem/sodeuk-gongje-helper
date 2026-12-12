import Foundation

/// Everything the user tells us about their year. Amounts are in KRW (원) for the 귀속연도.
public struct TaxProfile: Codable, Equatable, Sendable {
    public var salary: Int = 0
    public var prepaidIncomeTax: Int = 0
    /// nil for profiles saved before this choice existed.
    public var prepaidTaxSource: PrepaidTaxSource?

    public var isWoman = false
    public var isHouseholdHead = true
    public var isHomeless = true
    public var isSelfDisabled = false
    public var isSingleParent = false

    public var isMarried = false
    public var hasSpouseDeduction = false
    public var isSpouseDisabled = false
    public var children: [ChildInfo] = []
    public var dependents: [DependentInfo] = []

    public var nationalPension = 0
    public var healthInsurance = 0
    public var employmentInsurance = 0

    public var card = CardSpending()

    public var subscriptionSavings = 0
    public var leaseLoanRepayment = 0
    public var mortgageInterest = 0
    public var mortgageType: MortgageType = .longFixedNoGrace
    public var monthlyRentPaid = 0
    /// 월세로 살고 있어요 (월세 세액공제 안내 여부)
    public var isRenting = false

    public var pensionSavings = 0
    public var irp = 0
    public var growthFundInvestment = 0

    public var insurancePremium = 0
    public var disabledInsurancePremium = 0

    public var medicalSelfAndSpecial = 0
    public var medicalGeneral = 0
    public var medicalPremature = 0
    public var medicalInfertility = 0

    public var selfEducation = 0

    public var hometownDonation = 0
    public var politicalDonation = 0
    public var generalDonation = 0

    public var marriedThisYear = false
    /// 맞벌이 배우자의 총급여 (맞벌이 공제 나누기용)
    public var spouseSalary: Int?

    public init() {}

    public var isEmpty: Bool { salary == 0 }

    public var effectivePrepaidTaxSource: PrepaidTaxSource {
        prepaidTaxSource ?? (prepaidIncomeTax > 0 ? .payslip : .estimate)
    }

    /// Starting point for the next 귀속연도: keeps salary, family and housing, clears this year's spending.
    public func carriedOver() -> TaxProfile {
        var next = TaxProfile()
        next.salary = salary
        next.isWoman = isWoman
        next.isHouseholdHead = isHouseholdHead
        next.isHomeless = isHomeless
        next.isSelfDisabled = isSelfDisabled
        next.isSingleParent = isSingleParent
        next.isMarried = isMarried || marriedThisYear
        next.hasSpouseDeduction = hasSpouseDeduction
        next.isSpouseDisabled = isSpouseDisabled
        next.spouseSalary = spouseSalary
        next.children = children.map { var c = $0; c.educationExpense = 0; return c }
        next.dependents = dependents.map { var d = $0; d.age += 1; return d }
        next.isRenting = isRenting
        next.mortgageType = mortgageType
        return next
    }
}

public enum PrepaidTaxSource: String, Codable, CaseIterable, Sendable {
    /// 근로소득 간이세액표로 추정
    case estimate
    /// 급여명세서 금액 직접 입력
    case payslip
}

public struct CardSpending: Codable, Equatable, Sendable {
    public var credit = 0
    /// 체크카드·현금영수증·직불/선불
    public var debit = 0
    /// 도서·공연·박물관·영화·신문·수영장·헬스장 (총급여 7천만원 이하만 30%)
    public var culture = 0
    public var market = 0
    public var transit = 0

    public init() {}

    public var total: Int { credit + debit + culture + market + transit }
}

public enum MortgageType: String, Codable, CaseIterable, Sendable {
    /// 15년 이상, 고정금리 + 비거치식
    case longFixedNoGrace
    /// 15년 이상, 고정금리 또는 비거치식
    case longFixedOrNoGrace
    /// 15년 이상, 그 밖
    case longOther
    /// 10~15년, 고정금리 또는 비거치식
    case midFixedOrNoGrace

    public var cap: Int {
        switch self {
        case .longFixedNoGrace: 20_000_000
        case .longFixedOrNoGrace: 18_000_000
        case .longOther: 8_000_000
        case .midFixedOrNoGrace: 6_000_000
        }
    }
}

public struct ChildInfo: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var birthYear: Int
    public var isDisabled: Bool
    /// 몇째 (출산·입양 세액공제 계산용)
    public var birthOrder: Int
    public var isAdoptedThisYear: Bool
    public var schoolLevel: SchoolLevel
    public var educationExpense: Int

    public init(
        id: UUID = UUID(),
        name: String = "",
        birthYear: Int,
        isDisabled: Bool = false,
        birthOrder: Int = 1,
        isAdoptedThisYear: Bool = false,
        schoolLevel: SchoolLevel = .none,
        educationExpense: Int = 0
    ) {
        self.id = id
        self.name = name
        self.birthYear = birthYear
        self.isDisabled = isDisabled
        self.birthOrder = birthOrder
        self.isAdoptedThisYear = isAdoptedThisYear
        self.schoolLevel = schoolLevel
        self.educationExpense = educationExpense
    }
}

public enum SchoolLevel: String, Codable, CaseIterable, Sendable {
    case none
    /// 어린이집·유치원·취학 전 학원 (2026년까지는 일반 학원비 포함)
    case preschool
    /// 초·중·고 (초2 이하 예체능 학원비 포함)
    case school
    case university
}

public struct DependentInfo: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var relation: Relation
    public var age: Int
    public var isDisabled: Bool
    /// 같이 공제받을 수 있는 다른 가족(형제자매·배우자)의 총급여. "누가 받을까?" 비교용.
    public var otherClaimantSalary: Int?
    /// 상대방이 이미 공제받는 다른 부양가족 수, 카드 사용액, 연금저축·IRP (선택).
    public var otherClaimantDependents: Int?
    public var otherClaimantCard: Int?
    public var otherClaimantPension: Int?
    /// 이 가족의 의료비 (선택). 공제받는 사람 쪽에서만 공제돼요.
    public var medicalExpense: Int?

    public init(
        id: UUID = UUID(),
        relation: Relation,
        age: Int,
        isDisabled: Bool = false,
        otherClaimantSalary: Int? = nil,
        otherClaimantDependents: Int? = nil,
        otherClaimantCard: Int? = nil,
        otherClaimantPension: Int? = nil,
        medicalExpense: Int? = nil
    ) {
        self.id = id
        self.relation = relation
        self.age = age
        self.isDisabled = isDisabled
        self.otherClaimantSalary = otherClaimantSalary
        self.otherClaimantDependents = otherClaimantDependents
        self.otherClaimantCard = otherClaimantCard
        self.otherClaimantPension = otherClaimantPension
        self.medicalExpense = medicalExpense
    }

    public enum Relation: String, Codable, CaseIterable, Sendable {
        case parent
        case sibling
        case other
    }
}
