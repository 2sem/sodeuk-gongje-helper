import Domain
import SwiftUI

/// Advanced options on the planner: family members and living situation, each priced live.
struct FamilySituationCard: View {
    @Environment(AppViewModel.self) private var model
    @Environment(\.ads) private var ads
    @AppStorage("planner.familyExpanded") private var isExpanded = false
    @State private var showsCoupleSplit = false

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy) { isExpanded.toggle() }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "figure.2.and.child.holdinghands")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(RoundedRectangle(cornerRadius: 9).fill(Color.pink.gradient))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("가족·상황 (고급)").font(.headline)
                        Text(collapsedSummary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(isExpanded ? "접기" : "부모님, 자녀, 형제자매와 월세 여부를 설정해요")

            if isExpanded {
                VStack(alignment: .leading, spacing: 16) {
                    Divider().padding(.top, 12)
                    group("배우자") {
                        Toggle("결혼했어요", isOn: Binding(
                            get: { model.profile.isMarried },
                            set: {
                                model.profile.isMarried = $0
                                if $0 { model.profile.isSingleParent = false }
                                if !$0 {
                                    model.profile.hasSpouseDeduction = false
                                    model.profile.isSpouseDisabled = false
                                    model.profile.marriedThisYear = false
                                }
                            }
                        ))
                        .font(.subheadline)
                        if model.profile.isMarried {
                            Toggle("\(String(model.taxYear))년에 혼인신고 했어요", isOn: $model.profile.marriedThisYear)
                                .font(.subheadline)
                        }
                        Toggle(isOn: Binding(
                            get: { model.profile.hasSpouseDeduction },
                            set: { model.profile.hasSpouseDeduction = $0; if $0 { model.profile.isMarried = true; model.profile.isSingleParent = false } else { model.profile.isSpouseDisabled = false } }
                        )) {
                            MemberLabel(title: "소득 없는 배우자", detail: "연 소득 100만원 이하 (근로소득만 있으면 총급여 500만원 이하)", benefit: benefit(.spouse))
                        }
                        if model.profile.hasSpouseDeduction {
                            Toggle("배우자 장애인", isOn: $model.profile.isSpouseDisabled).font(.subheadline)
                        }
                        if model.profile.isMarried && !model.profile.hasSpouseDeduction {
                            Button {
                                RewardUnlock.open(with: ads) { showsCoupleSplit = true }
                            } label: {
                                HStack(spacing: 6) {
                                    Label("맞벌이 공제 나누기", systemImage: "arrow.left.arrow.right")
                                        .font(.subheadline.weight(.semibold))
                                    AdBadge()
                                }
                            }
                            .accessibilityHint("카드·의료비·자녀 공제를 부부 중 누가 받으면 좋은지 알려줘요")
                        }
                    }

                    group("자녀") {
                        ForEach($model.profile.children) { $child in
                            ChildRow(child: $child, taxYear: model.taxYear, benefit: benefit(.child(child.id))) {
                                model.profile.children.removeAll { $0.id == child.id }
                            }
                        }
                        AddButton(title: "자녀 추가") {
                            let order = model.profile.children.count + 1
                            model.profile.children.append(ChildInfo(birthYear: model.taxYear - 5, birthOrder: order))
                        }
                    }

                    group("부모·조부모") {
                        ForEach($model.profile.dependents) { $dependent in
                            if dependent.relation == .parent {
                                DependentRow(dependent: $dependent, benefit: benefit(.dependent(dependent.id))) {
                                    model.profile.dependents.removeAll { $0.id == dependent.id }
                                }
                            }
                        }
                        AddButton(title: "부모님 추가") {
                            model.profile.dependents.append(DependentInfo(relation: .parent, age: 65))
                        }
                    }

                    group("형제자매") {
                        ForEach($model.profile.dependents) { $dependent in
                            if dependent.relation == .sibling {
                                DependentRow(dependent: $dependent, benefit: benefit(.dependent(dependent.id))) {
                                    model.profile.dependents.removeAll { $0.id == dependent.id }
                                }
                            }
                        }
                        AddButton(title: "형제자매 추가") {
                            model.profile.dependents.append(DependentInfo(relation: .sibling, age: 15))
                        }
                    }

                    Text("부양가족은 연 소득 100만원 이하여야 해요. 부모님은 형제자매 중 한 명만 공제받을 수 있으니, 연봉(세율)이 높은 사람이 받는 게 유리해요. 따로 살아도 실제로 부양하면 받을 수 있어요.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    group("내 상황") {
                        Toggle("월세 살아요", isOn: $model.profile.isRenting)
                        Toggle("무주택 세대주예요", isOn: Binding(
                            get: { model.profile.isHomeless && model.profile.isHouseholdHead },
                            set: { model.profile.isHomeless = $0; model.profile.isHouseholdHead = $0 }
                        ))
                        Toggle("여성이에요", isOn: $model.profile.isWoman)
                        if !model.profile.isMarried {
                            Toggle("한부모예요", isOn: $model.profile.isSingleParent)
                        }
                        Toggle("본인 장애인", isOn: $model.profile.isSelfDisabled)
                    }
                    .font(.subheadline)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.cardBackground))
        .sheet(isPresented: $showsCoupleSplit) {
            CoupleSplitSheet()
        }
    }

    private var collapsedSummary: String {
        let p = model.profile
        let parents = p.dependents.filter { $0.relation == .parent }.count
        let siblings = p.dependents.filter { $0.relation == .sibling }.count
        var parts: [String] = []
        if p.hasSpouseDeduction { parts.append("배우자") }
        if !p.children.isEmpty { parts.append("자녀 \(p.children.count)") }
        if parents > 0 { parts.append("부모 \(parents)") }
        if siblings > 0 { parts.append("형제 \(siblings)") }
        if p.isRenting { parts.append("월세") }
        guard !parts.isEmpty else { return "부모님·자녀·형제자매, 월세 여부를 넣으면 더 정확해요" }
        let total = model.plan.familyBenefits.reduce(0) { $0 + $1.saving }
        return parts.joined(separator: " · ") + (total > 0 ? " · 가족 공제 −\(Money.short(total))" : "")
    }

    private func benefit(_ member: FamilyBenefit.Member) -> FamilyBenefit? {
        model.plan.familyBenefits.first { $0.member == member }
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            content()
        }
    }
}

private struct MemberLabel: View {
    let title: String
    var detail: String?
    let benefit: FamilyBenefit?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(title).font(.subheadline)
                if let benefit, benefit.ineligibleReason == nil, benefit.saving > 0 {
                    Text("−" + Money.short(benefit.saving))
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.saving)
                }
            }
            if let reason = benefit?.ineligibleReason {
                Label(reason, systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .foregroundStyle(Theme.payment)
            } else if let detail {
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private struct ChildRow: View {
    @Binding var child: ChildInfo
    let taxYear: Int
    let benefit: FamilyBenefit?
    let onDelete: () -> Void

    var body: some View {
        let age = taxYear - child.birthYear
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                MemberLabel(title: "\(String(child.birthYear))년생 · 만 \(max(0, age))세", detail: nil, benefit: benefit)
                Spacer()
                Stepper("출생연도", value: $child.birthYear, in: (taxYear - 40)...taxYear)
                    .labelsHidden()
                    .accessibilityValue("\(String(child.birthYear))년생")
                DeleteButton(action: onDelete)
            }
            HStack(spacing: 12) {
                Toggle("장애인", isOn: $child.isDisabled).toggleStyle(.button)
                if age == 0 {
                    Toggle("올해 출생·입양", isOn: .constant(true)).toggleStyle(.button).disabled(true)
                }
            }
            .font(.caption)
        }
    }
}

private struct DependentRow: View {
    @Binding var dependent: DependentInfo
    let benefit: FamilyBenefit?
    let onDelete: () -> Void
    @Environment(\.ads) private var ads
    @State private var showsCompare = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                MemberLabel(title: "만 \(dependent.age)세", detail: hint, benefit: benefit)
                Spacer()
                Stepper("나이", value: $dependent.age, in: 0...110)
                    .labelsHidden()
                    .accessibilityValue("만 \(dependent.age)세")
                DeleteButton(action: onDelete)
            }
            HStack(spacing: 12) {
                Toggle("장애인 (중증환자 포함)", isOn: $dependent.isDisabled).toggleStyle(.button)
                if dependent.relation == .parent, benefit?.ineligibleReason == nil {
                    Button {
                        RewardUnlock.open(with: ads) { showsCompare = true }
                    } label: {
                        HStack(spacing: 4) {
                            Label("누가 받을까?", systemImage: "person.2.fill")
                            AdBadge()
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }
            .font(.caption)
        }
        .sheet(isPresented: $showsCompare) {
            ClaimCompareSheet(dependentID: dependent.id)
        }
    }

    private var hint: String? {
        guard dependent.relation == .parent else { return nil }
        if dependent.age >= 70 { return "경로우대 100만원 추가 공제 · 의료비 한도 없음" }
        if dependent.age >= 65 { return "의료비 한도(700만원) 없이 공제돼요" }
        return nil
    }
}

private struct AddButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: "plus.circle.fill").font(.subheadline)
        }
        .buttonStyle(.borderless)
    }
}

private struct DeleteButton: View {
    let action: () -> Void

    var body: some View {
        Button(role: .destructive, action: action) {
            Image(systemName: "minus.circle.fill").foregroundStyle(.red)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("삭제")
    }
}
