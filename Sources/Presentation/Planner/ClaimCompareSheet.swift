import Domain
import SwiftUI

/// Compares claiming one dependent (보통 부모님) myself vs a sibling or spouse.
struct ClaimCompareSheet: View {
    let dependentID: DependentInfo.ID
    @Environment(AppViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                if let index = model.profile.dependents.firstIndex(where: { $0.id == dependentID }) {
                    let dependent = model.profile.dependents[index]
                    Section {
                        MoneyField(
                            title: "형제자매·배우자 연봉",
                            value: Binding(
                                get: { model.profile.dependents[index].otherClaimantSalary ?? 0 },
                                set: { model.profile.dependents[index].otherClaimantSalary = $0 }
                            ),
                            help: "같이 부모님을 공제받을 수 있는 사람의 총급여예요. 그 사람의 다른 공제는 없다고 가정하고 계산해요.",
                            chips: [10_000_000]
                        )
                    } header: {
                        Text("\(dependent.relation.title) · 만 \(dependent.age)세")
                    } footer: {
                        Text("부모님 한 분은 형제자매·배우자 중 한 명만 공제받을 수 있어요.")
                    }

                    if let salary = dependent.otherClaimantSalary, salary > 0,
                       let result = CompareDependentClaimUseCase().execute(
                           profile: model.profile, dependentID: dependentID, otherSalary: salary, rules: model.rules
                       ) {
                        Section {
                            ClaimBar(title: "내가 받으면", saving: result.mySaving, rate: result.myMarginalRate,
                                     isBest: result.recommended == .me, maxSaving: max(result.mySaving, result.otherSaving))
                            ClaimBar(title: "상대가 받으면", saving: result.otherSaving, rate: result.otherMarginalRate,
                                     isBest: result.recommended == .other, maxSaving: max(result.mySaving, result.otherSaving))
                        } header: {
                            Text("줄어드는 세금")
                        }

                        Section {
                            Label(recommendation(result), systemImage: "lightbulb.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.saving)
                            Text("공제받는 사람만 부모님 의료비·카드 사용액도 넣을 수 있어요. 의료비가 크다면 그 사람 쪽으로 몰아주세요.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("누가 공제받을까?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("완료") { dismiss() }
                }
            }
        }
    }

    private func recommendation(_ result: CompareDependentClaimUseCase.Result) -> String {
        switch result.recommended {
        case .me: "내가 받으면 \(Money.won(result.difference)) 더 아낄 수 있어요"
        case .other: "상대가 받으면 \(Money.won(result.difference)) 더 아낄 수 있어요"
        case nil: "누가 받아도 줄어드는 세금이 같아요"
        }
    }
}

private struct ClaimBar: View {
    let title: String
    let saving: Int
    let rate: Double
    let isBest: Bool
    let maxSaving: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.subheadline)
                if isBest {
                    Text("추천")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Capsule().fill(Theme.saving.opacity(0.15)))
                        .foregroundStyle(Theme.saving)
                }
                Spacer()
                Text("−" + Money.won(saving))
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(isBest ? Theme.saving : .primary)
            }
            ProgressView(value: Double(saving), total: Double(max(maxSaving, 1)))
                .tint(isBest ? Theme.saving : .gray)
            Text("한계세율 \(Money.percent(rate))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
