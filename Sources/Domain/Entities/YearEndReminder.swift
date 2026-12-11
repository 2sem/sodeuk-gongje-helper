import Foundation

/// A local notification before Dec 31, the last day spending still counts for the 귀속연도.
public struct YearEndReminder: Equatable, Sendable {
    public static let idPrefix = "yearEnd."

    public var id: String
    public var date: DateComponents
    public var title: String
    public var body: String
}

public enum YearEndReminderPlanner {
    /// December days that get a reminder at 10:00.
    public static let days = [1, 20, 29]
    /// Items that must be paid by Dec 31 and can be topped up on short notice.
    static let kinds: [SpendingGuide.Kind] = [.pension, .hometown, .political, .card, .cardExtra, .subscription]

    public static func reminders(plan: SpendingPlan, taxYear: Int, now: Date, calendar: Calendar = .current) -> [YearEndReminder] {
        let combined = plan.combinedRemainingSaving
        guard combined >= 10_000 else { return [] }
        // 전통시장·대중교통 is priced as if the base card deduction were already full.
        let cardFull = !plan.guides.contains { $0.kind == .card && $0.isEligible && $0.remainingSpend > 0 }
        let open = plan.guides
            .filter { kinds.contains($0.kind) && $0.isEligible && $0.remainingSpend > 0 && $0.remainingSaving >= 10_000 }
            .filter { $0.kind != .cardExtra || cardFull }
            .sorted { $0.remainingSaving > $1.remainingSaving }
        guard let top = open.first else { return [] }
        let total = min(open.reduce(0) { $0 + $1.remainingSaving }, combined)
        var body = "\(name(top.kind))에 \(Money.short(top.remainingSpend)) 더 \(verb(top.kind)) \(Money.short(min(top.remainingSaving, combined))) 돌려받아요."
        if open.count > 1 {
            body += " 남은 혜택은 모두 \(Money.short(total))이에요."
        }
        return days.compactMap { day in
            let components = DateComponents(year: taxYear, month: 12, day: day, hour: 10)
            guard let date = calendar.date(from: components), date > now else { return nil }
            let left = 31 - day
            return YearEndReminder(
                id: "\(YearEndReminder.idPrefix)\(taxYear)-12-\(day)",
                date: components,
                title: "올해 공제 마감까지 \(left)일 남았어요",
                body: body
            )
        }
    }

    static func name(_ kind: SpendingGuide.Kind) -> String {
        switch kind {
        case .pension: "연금저축·IRP"
        case .hometown: "고향사랑기부"
        case .political: "정치후원금"
        case .card: "체크카드"
        case .cardExtra: "전통시장·대중교통"
        case .subscription: "주택청약"
        default: "공제 항목"
        }
    }

    static func verb(_ kind: SpendingGuide.Kind) -> String {
        switch kind {
        case .pension, .subscription: "넣으면"
        case .hometown, .political: "기부하면"
        default: "쓰면"
        }
    }
}
