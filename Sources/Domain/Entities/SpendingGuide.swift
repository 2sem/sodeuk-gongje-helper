import Foundation

/// "얼마를 쓰면 얼마를 돌려받나" for one spending category, for a given salary/family situation.
public struct SpendingGuide: Equatable, Identifiable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case hometown
        case political
        case pension
        case card
        case cardExtra
        case rent
        case subscription
        case medical
        /// 본인·65세 이상·장애인 의료비 (한도 없음)
        case medicalSelf
        case insurance
        case growthFund
    }

    /// What kind of money it is, so users can tell real costs from money they keep.
    public enum MoneyType: String, Sendable {
        /// 어차피 쓰는 생활비 (카드)
        case living
        /// 내 돈으로 남는 저축·투자
        case savings
        /// 기부 (답례품 등 일부 돌아옴)
        case donation
        /// 필요할 때만 쓰는 지출 (월세·의료비·보험료)
        case expense
    }

    public struct Point: Equatable, Sendable {
        public var spend: Int
        public var saving: Int
    }

    public var kind: Kind
    public var moneyType: MoneyType
    /// 이 금액까지는 써도 혜택이 없어요 (예: 카드 25% 문턱, 의료비 3%).
    public var startsAfter: Int
    /// 이 금액을 쓰면 받을 수 있는 혜택을 모두 받아요.
    public var fullBenefitAt: Int
    /// fullBenefitAt만큼 썼을 때 줄어드는 세금 (지방소득세 포함).
    public var maxSaving: Int
    /// 사용자가 지금까지 입력한 금액과 그때 절세액.
    public var currentSpend: Int
    public var currentSaving: Int
    /// 혜택이 없는 이유 (소득 요건 등). nil이면 받을 수 있어요.
    public var ineligibleReason: String?
    /// 그래프용 (쓴 돈, 절세액) 표본.
    public var curve: [Point]

    public var id: Kind { kind }
    /// 생활 속에서 금액을 고를 수 있는 항목 (월세·의료비처럼 필요할 때만 쓰는 지출과 큰 목돈 투자는 제외).
    public var isPlannable: Bool {
        switch kind {
        case .hometown, .political, .pension, .card, .cardExtra, .subscription: true
        case .rent, .medical, .medicalSelf, .insurance, .growthFund: false
        }
    }
    public var isEligible: Bool { ineligibleReason == nil && maxSaving > 0 }

    /// 혜택 구간에서 1원당 돌려받는 비율.
    public var returnRate: Double {
        let effective = fullBenefitAt - startsAfter
        guard effective > 0 else { return 0 }
        return Double(maxSaving) / Double(effective)
    }

    /// 혜택을 다 받으려면 더 써야 하는 금액.
    public var remainingSpend: Int { max(0, fullBenefitAt - currentSpend) }
    public var remainingSaving: Int { max(0, maxSaving - currentSaving) }
}

public struct SpendingPlan: Equatable, Sendable {
    public var salary: Int
    /// 공제를 하나도 안 받을 때 낼 세금 (지방소득세 포함). 돌려받을 수 있는 최대치.
    public var baseTax: Int
    public var guides: [SpendingGuide]
    /// 고를 수 있는 항목(`isPlannable`)을 혜택 최대치까지 썼을 때 (세금이 바닥나면 합보다 작아요).
    public var combinedSpend: Int
    public var combinedSaving: Int
    /// 가족 한 명 한 명이 줄여 주는 세금 (인적공제·자녀세액공제).
    public var familyBenefits: [FamilyBenefit]
    /// combinedSpend 중 저축으로 남는 돈과 생활비로 쓰는 돈.
    public var combinedSavingsPortion: Int
    public var combinedLivingPortion: Int
    /// 고를 수 있는 항목에 지금까지 입력한 금액(최대치까지)과 그걸로 이미 줄어든 세금.
    public var combinedCurrentSpend: Int = 0
    public var combinedCurrentSaving: Int = 0

    public var combinedRemainingSaving: Int { max(0, combinedSaving - combinedCurrentSaving) }
    public var combinedRemainingSpend: Int { max(0, combinedSpend - combinedCurrentSpend) }
}

/// How much one family member lowers the tax (기본공제 + 추가공제 + 자녀세액공제).
public struct FamilyBenefit: Equatable, Identifiable, Sendable {
    public enum Member: Hashable, Sendable {
        case spouse
        case child(UUID)
        case dependent(UUID)
    }

    public var member: Member
    /// 지방소득세 포함
    public var saving: Int
    /// 공제 대상이 아닌 이유 (나이 요건 등)
    public var ineligibleReason: String?

    public var id: Member { member }
}
