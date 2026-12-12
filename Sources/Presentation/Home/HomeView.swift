import Domain
import SwiftUI

enum EditSection: String, CaseIterable, Identifiable, Hashable {
    case income, family, card, housing, pension, insuranceMedical, education, donation

    var id: String { rawValue }

    var title: String {
        switch self {
        case .income: "급여·이미 낸 세금"
        case .family: "가족·결혼·출산"
        case .card: "카드·현금영수증"
        case .housing: "월세·청약·주택대출"
        case .pension: "연금저축·IRP·투자"
        case .insuranceMedical: "4대보험·보험·의료비"
        case .education: "교육비"
        case .donation: "기부금"
        }
    }

    var icon: String {
        switch self {
        case .income: "wonsign.circle.fill"
        case .family: "figure.2.and.child.holdinghands"
        case .card: "creditcard.fill"
        case .housing: "house.fill"
        case .pension: "chart.line.uptrend.xyaxis"
        case .insuranceMedical: "cross.case.fill"
        case .education: "graduationcap.fill"
        case .donation: "heart.fill"
        }
    }

    var tint: Color {
        switch self {
        case .income: .blue
        case .family: .pink
        case .card: .indigo
        case .housing: .orange
        case .pension: .green
        case .insuranceMedical: .red
        case .education: .purple
        case .donation: .teal
        }
    }

    var kinds: [DeductionKind] {
        switch self {
        case .income: [.earnedIncomeCredit]
        case .family: [.personalBasic, .personalAdditional, .childCredit, .birthCredit, .marriageCredit]
        case .card: [.card]
        case .housing: [.housingFund, .subscription, .rentCredit]
        case .pension: [.pensionCredit, .growthFund]
        case .insuranceMedical: [.nationalPension, .socialInsurance, .insuranceCredit, .medicalCredit]
        case .education: [.educationCredit]
        case .donation: [.donationCredit, .hometownCredit, .politicalCredit]
        }
    }
}

enum Route: Hashable {
    case edit(EditSection)
    case result
    case tips
    case checklist
    case about
}

public struct RootView: View {
    @Environment(AppViewModel.self) private var model

    public init() {}

    public var body: some View {
        @Bindable var model = model
        TabView {
            PlannerView()
                .tabItem { Label("얼마 쓸까", systemImage: "wonsign.circle") }
            HomeView()
                .tabItem { Label("내 환급액", systemImage: "list.bullet.rectangle") }
        }
            .fullScreenCover(isPresented: Binding(
                get: { !model.hasCompletedOnboarding },
                set: { model.hasCompletedOnboarding = !$0 }
            )) {
                OnboardingView()
            }
            .task { await model.refreshRules() }
            .overlay(alignment: .top) {
                if let notice = model.rulesUpdateNotice {
                    Label(notice, systemImage: "arrow.down.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.thinMaterial, in: Capsule())
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .task {
                            try? await Task.sleep(for: .seconds(3))
                            model.rulesUpdateNotice = nil
                        }
                }
            }
            .animation(.default, value: model.rulesUpdateNotice)
    }
}

struct HomeView: View {
    @Environment(AppViewModel.self) private var model
    @Environment(\.ads) private var ads
    @State private var path: [Route] = []

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 16) {
                    RulesFallbackBanner()
                        .padding(.top, 8)
                    HeroCard(path: $path)
                    if !model.tips.isEmpty {
                        TipsTeaser(path: $path)
                    }
                    ads.nativeAdView(placement: "refund")
                    sections
                    footer
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("소득공제도우미")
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
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .edit(let section): EditScreen(section: section)
                case .result: ResultDetailView()
                case .tips: TipsView()
                case .checklist: ChecklistView()
                case .about: AboutView()
                }
            }
        }
    }

    private var sections: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("공제 항목")
                .font(.headline)
                .padding(.leading, 4)
            VStack(spacing: 0) {
                ForEach(EditSection.allCases) { section in
                    NavigationLink(value: Route.edit(section)) {
                        SectionRow(section: section)
                    }
                    .buttonStyle(.plain)
                    if section != EditSection.allCases.last {
                        Divider().padding(.leading, 60)
                    }
                }
            }
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.cardBackground))
        }
    }

    private var footer: some View {
        VStack(spacing: 0) {
            NavigationLink(value: Route.checklist) {
                FooterRow(icon: "checklist", title: "회사에 낼 서류 체크리스트")
            }
            Divider().padding(.leading, 52)
            NavigationLink(value: Route.about) {
                FooterRow(icon: "info.circle", title: "계산 기준 · 개인정보")
            }
        }
        .buttonStyle(.plain)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.cardBackground))
    }
}

private struct FooterRow: View {
    let icon: String
    let title: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).frame(width: 28).foregroundStyle(.secondary)
            Text(title)
            Spacer()
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
        }
        .padding(16)
        .contentShape(Rectangle())
    }
}

private struct HeroCard: View {
    @Environment(AppViewModel.self) private var model
    @Binding var path: [Route]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("\(String(model.taxYear))년 귀속 연말정산")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if model.profile.isEmpty {
                Text("총급여만 넣어도\n예상 환급액을 바로 알려드려요")
                    .font(.title2.bold())
                Button {
                    path.append(.edit(.income))
                } label: {
                    Text("1분 만에 시작하기")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            } else {
                Text(model.result.refund >= 0 ? "예상 환급액" : "예상 추가 납부액")
                    .font(.headline)
                RefundAmountText(refund: model.result.refund)
                HStack(spacing: 16) {
                    Stat(title: "결정세액", value: model.result.totalTax)
                    Stat(title: "이미 낸 세금", value: model.result.prepaidIncomeTax + model.result.prepaidIncomeTax / 10)
                    Stat(title: "실효세율", text: Money.percent(model.result.effectiveRate))
                }
                if model.result.isPrepaidEstimated {
                    Label("이미 낸 세금은 연봉으로 추정했어요. 급여명세서 금액을 넣으면 더 정확해요", systemImage: "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(Theme.payment)
                } else if model.result.prepaidIncomeTax == 0 && model.profile.salary > 0 {
                    Label("이미 낸 세금이 0원이에요. 급여명세서의 소득세를 넣거나 연봉으로 추정을 고르세요", systemImage: "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(Theme.payment)
                }
                Button {
                    path.append(.result)
                } label: {
                    HStack {
                        Text("어떻게 계산됐는지 보기")
                        Image(systemName: "chevron.right")
                    }
                    .font(.subheadline)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 20).fill(Theme.cardBackground))
        .padding(.top, 8)
    }
}

private struct Stat: View {
    let title: String
    var value: Int?
    var text: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(text ?? Money.short(value ?? 0))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

private struct TipsTeaser: View {
    @Environment(AppViewModel.self) private var model
    @Binding var path: [Route]

    var body: some View {
        Button {
            path.append(.tips)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: "sparkles")
                        .foregroundStyle(Theme.saving)
                    if model.potentialSaving > 0 {
                        Text("올해 안에 최대 \(Money.short(model.potentialSaving)) 더 돌려받을 수 있어요")
                            .font(.headline)
                    } else {
                        Text("놓치기 쉬운 절세 포인트 \(model.tips.count)개")
                            .font(.headline)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
                }
                ForEach(model.tips.prefix(2)) { tip in
                    HStack(alignment: .firstTextBaseline) {
                        Text("•")
                        Text(tip.title).lineLimit(1)
                        Spacer()
                        if let saving = tip.estimatedSaving {
                            Text("+" + Money.short(saving))
                                .foregroundStyle(Theme.saving)
                                .monospacedDigit()
                        }
                    }
                    .font(.subheadline)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.saving.opacity(0.1)))
        }
        .buttonStyle(.plain)
    }
}

private struct SectionRow: View {
    @Environment(AppViewModel.self) private var model
    let section: EditSection

    var body: some View {
        let amounts = section.kinds.map { model.result.amount(of: $0) }
        let incomeKinds: Set<DeductionKind> = [.personalBasic, .personalAdditional, .nationalPension, .socialInsurance, .housingFund, .subscription, .card, .growthFund]
        let incomeDeduction = zip(section.kinds, amounts).filter { incomeKinds.contains($0.0) }.reduce(0) { $0 + $1.1 }
        let taxCredit = zip(section.kinds, amounts).filter { !incomeKinds.contains($0.0) }.reduce(0) { $0 + $1.1 }

        HStack(spacing: 12) {
            Image(systemName: section.icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(RoundedRectangle(cornerRadius: 9).fill(section.tint.gradient))
            VStack(alignment: .leading, spacing: 2) {
                Text(section.title)
                Group {
                    if section == .income {
                        Text(model.profile.salary > 0 ? "총급여 \(Money.short(model.profile.salary))" : "여기부터 입력해 주세요")
                    } else if incomeDeduction == 0 && taxCredit == 0 {
                        Text("입력 전 · 해당 없으면 건너뛰세요")
                    } else {
                        Text([
                            incomeDeduction > 0 ? "소득공제 \(Money.short(incomeDeduction))" : nil,
                            taxCredit > 0 ? "세액공제 \(Money.short(taxCredit))" : nil,
                        ].compactMap { $0 }.joined(separator: " · "))
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            if incomeDeduction + taxCredit > 0 || (section == .income && model.profile.salary > 0) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.saving)
            }
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}
