import Foundation

public struct SavingTip: Equatable, Identifiable, Sendable {
    public enum Kind: String, Sendable {
        case pension
        case hometown
        case cardThreshold
        case cardDebit
        case subscription
        case rent
        case marriage
        case medicalSpouse
        case standardCredit
        case noTaxLeft
        case growthFund
    }

    public var kind: Kind
    public var title: String
    public var detail: String
    /// 지방소득세 포함 예상 절세액. `nil` = 금액 산정이 어려운 안내성 팁.
    public var estimatedSaving: Int?
    /// 올해 12월 31일까지 행동해야 효과가 있는지
    public var needsActionThisYear: Bool

    public var id: Kind { kind }

    public init(kind: Kind, title: String, detail: String, estimatedSaving: Int?, needsActionThisYear: Bool) {
        self.kind = kind
        self.title = title
        self.detail = detail
        self.estimatedSaving = estimatedSaving
        self.needsActionThisYear = needsActionThisYear
    }
}
