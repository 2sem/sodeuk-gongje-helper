import Domain
import SwiftUI

/// Main screen: type an annual salary, see how much to spend in each category and what comes back.
struct PlannerView: View {
    @Environment(AppViewModel.self) private var model
    @Environment(\.ads) private var ads
    @State private var path: [SpendingGuide.Kind] = []
    @FocusState private var salaryFocused: Bool

    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 16) {
                    if model.isSettlementPeriod {
                        SettlementCard()
                            .padding(.top, 8)
                    }
                    RulesFallbackBanner()
                    salaryCard
                    if model.plan.salary > 0 {
                        FamilySituationCard()
                        summaryCard
                        guideList
                        if model.canScheduleReminders {
                            ReminderCard()
                        }
                        Text("총급여·가족 정보로 계산한 추정치예요(지방소득세 포함). 다른 공제가 많으면 실제 혜택은 줄 수 있어요.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color(.systemGroupedBackground))
            .task(id: model.hasCompletedOnboarding) {
                guard model.hasCompletedOnboarding, model.profile.salary == 0 else { return }
                // Wait for the onboarding cover to finish dismissing before raising the keyboard.
                try? await Task.sleep(for: .milliseconds(600))
                salaryFocused = true
            }
            .navigationTitle("얼마 쓰면 돌려받을까")
            .navigationDestination(for: SpendingGuide.Kind.self) { kind in
                GuideDetailView(kind: kind)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if model.isSettlementPeriod {
                        Text("제출 기간")
                            .font(.subheadline.bold())
                            .foregroundStyle(Theme.payment)
                    } else if let days = model.daysLeft {
                        Text(days == 0 ? "오늘 마감" : "D-\(days)")
                            .font(.subheadline.bold())
                            .foregroundStyle(days <= 31 ? Theme.payment : .secondary)
                            .accessibilityLabel("올해 공제 마감까지 \(days)일")
                    }
                }
            }
        }
    }

    private var salaryCard: some View {
        @Bindable var model = model
        return VStack(alignment: .leading, spacing: 8) {
            Text("\(String(model.taxYear))년 연봉(총급여)")
                .font(.headline)
            MoneyField(
                title: "연봉",
                value: $model.profile.salary,
                help: "비과세 수당(식대 월 20만원 등)을 뺀 금액이 총급여예요. 모르면 연봉을 그대로 넣어도 괜찮아요.",
                chips: [1_000_000, 10_000_000],
                focus: $salaryFocused
            )
            if model.profile.salary == 0 {
                Text("연봉을 넣으면 항목별로 얼마를 써야 세금을 돌려받는지 바로 알려드려요.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack {
                    ForEach([30_000_000, 50_000_000, 70_000_000], id: \.self) { preset in
                        Button(Money.short(preset)) { model.profile.salary = preset }
                            .buttonStyle(.bordered)
                    }
                }
                .font(.subheadline)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.cardBackground))
        .padding(.top, 8)
    }

    private var summaryCard: some View {
        let plan = model.plan
        return VStack(alignment: .leading, spacing: 10) {
            if plan.baseTax == 0 {
                Label("이 연봉은 공제 전에도 낼 세금이 거의 없어요", systemImage: "checkmark.seal.fill")
                    .font(.headline)
                    .foregroundStyle(Theme.saving)
                Text("결정세액이 0원이면 더 써도 돌려받을 세금이 없어요. 맞벌이라면 카드·의료비를 배우자 쪽으로 몰아주세요.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Text("공제를 하나도 안 받으면 세금 \(Money.won(plan.baseTax))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("최대 \(Money.won(plan.combinedSaving))")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.saving)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(.snappy, value: plan.combinedSaving)
                Text("카드·연금·청약·기부를 혜택 최대치까지 채우면 돌려받는 세금이에요.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack(spacing: 16) {
                    PlanStat(title: "생활비(카드)", amount: plan.combinedLivingPortion, color: SpendingGuide.MoneyType.living.color)
                    PlanStat(title: "저축", amount: plan.combinedSavingsPortion, color: SpendingGuide.MoneyType.savings.color)
                    PlanStat(title: "기부", amount: plan.combinedSpend - plan.combinedLivingPortion - plan.combinedSavingsPortion, color: SpendingGuide.MoneyType.donation.color)
                }
                if plan.combinedSaving >= plan.baseTax {
                    Label("이만큼 쓰면 낼 세금이 0원이 돼요. 그 이상은 써도 더 돌려받지 못해요.", systemImage: "exclamationmark.circle")
                        .font(.caption)
                        .foregroundStyle(Theme.payment)
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("이미 채움 \(Money.won(plan.combinedCurrentSaving))")
                            .foregroundStyle(Theme.saving)
                        Spacer()
                        Text("남은 혜택 \(Money.won(plan.combinedRemainingSaving))")
                            .foregroundStyle(.secondary)
                    }
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    ProgressView(value: Double(plan.combinedCurrentSaving), total: Double(max(plan.combinedSaving, 1)))
                        .tint(Theme.saving)
                    Text(plan.combinedRemainingSaving == 0
                         ? "고를 수 있는 혜택을 모두 채웠어요 🎉"
                         : "\(Money.won(plan.combinedRemainingSpend)) 더 쓰면 \(Money.won(plan.combinedRemainingSaving)) 더 돌려받아요")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 20).fill(Theme.cardBackground))
    }

    private var guideList: some View {
        let eligible = model.plan.guides.filter(\.isEligible)
        let others = model.plan.guides.filter { !$0.isEligible }
        return VStack(alignment: .leading, spacing: 8) {
            if !eligible.isEmpty {
                Text("돌려받는 비율이 높은 순")
                    .font(.headline)
                    .padding(.leading, 4)
                ForEach(Array(eligible.enumerated()), id: \.element.id) { index, guide in
                    NavigationLink(value: guide.kind) { GuideCard(guide: guide) }
                        .buttonStyle(.plain)
                    if index == min(1, eligible.count - 1) {
                        ads.nativeAdView(placement: "planner")
                    }
                }
            }
            if !others.isEmpty {
                DisclosureGroup("지금 조건에서 혜택이 없는 항목 \(others.count)개") {
                    VStack(spacing: 8) {
                        ForEach(others) { guide in
                            HStack(alignment: .top, spacing: 12) {
                                GuideIcon(kind: guide.kind).opacity(0.5)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(guide.kind.title).font(.subheadline.weight(.semibold))
                                    Text(guide.ineligibleReason ?? "").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                        }
                    }
                    .padding(.top, 8)
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 16).fill(Theme.cardBackground))
            }
        }
    }
}

private struct PlanStat: View {
    let title: String
    let amount: Int
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(color)
            Text(Money.short(amount)).font(.subheadline.weight(.semibold)).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

struct GuideIcon: View {
    let kind: SpendingGuide.Kind

    var body: some View {
        Image(systemName: kind.icon)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 32, height: 32)
            .background(RoundedRectangle(cornerRadius: 9).fill(kind.tint.gradient))
            .accessibilityHidden(true)
    }
}

private struct GuideCard: View {
    let guide: SpendingGuide

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                GuideIcon(kind: guide.kind)
                VStack(alignment: .leading, spacing: 2) {
                    Text(guide.kind.title).font(.headline)
                    Text(guide.moneyType.label)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(guide.moneyType.color)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("+" + Money.short(guide.maxSaving))
                        .font(.headline)
                        .monospacedDigit()
                        .foregroundStyle(Theme.saving)
                    Text("\(Money.percent(guide.returnRate)) 환급")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
            }
            Text(headline)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            SpendBar(guide: guide)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.cardBackground))
        .accessibilityElement(children: .combine)
    }

    private var headline: AttributedString {
        var text: AttributedString
        if guide.startsAfter > 0 {
            text = AttributedString("\(Money.short(guide.startsAfter))까지는 혜택이 없고, ")
            text += bold("총 \(Money.short(guide.fullBenefitAt))")
            text += AttributedString(" 쓰면 다 받아요")
        } else {
            text = bold("연 \(Money.short(guide.fullBenefitAt))")
            text += AttributedString(" 쓰면 최대 혜택이에요")
        }
        if guide.currentSpend > 0 {
            text += AttributedString(guide.remainingSpend > 0 ? " · \(Money.short(guide.remainingSpend)) 남음" : " · 다 채웠어요")
        }
        return text
    }

    private func bold(_ s: String) -> AttributedString {
        var a = AttributedString(s)
        a.font = .subheadline.bold()
        return a
    }
}

/// Bar from 0 to fullBenefitAt: grey "no benefit" zone, coloured benefit zone, and the user's current spend.
struct SpendBar: View {
    let guide: SpendingGuide

    var body: some View {
        GeometryReader { geo in
            let total = Double(max(guide.fullBenefitAt, 1))
            let startX = geo.size.width * min(1, Double(guide.startsAfter) / total)
            let currentX = geo.size.width * min(1, Double(guide.currentSpend) / total)
            ZStack(alignment: .leading) {
                Capsule().fill(Color(.tertiarySystemFill))
                Capsule()
                    .fill(guide.kind.tint.opacity(0.25))
                    .frame(width: geo.size.width - startX)
                    .offset(x: startX)
                if guide.currentSpend > 0 {
                    Capsule().fill(guide.kind.tint).frame(width: max(6, currentX))
                }
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}
