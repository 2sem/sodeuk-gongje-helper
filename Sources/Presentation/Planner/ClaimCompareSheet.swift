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
                            help: "같이 부모님을 공제받을 수 있는 사람의 총급여예요. 그 사람의 다른 공제는 아래에 넣을 수 있어요.",
                            chips: [10_000_000]
                        )
                    } header: {
                        Text("\(dependent.relation.title) · 만 \(dependent.age)세")
                    } footer: {
                        Text("부모님 한 분은 형제자매·배우자 중 한 명만 공제받을 수 있어요.")
                    }

                    Section {
                        Stepper(
                            "다른 부양가족 \(dependent.otherClaimantDependents ?? 0)명",
                            value: Binding(
                                get: { model.profile.dependents[index].otherClaimantDependents ?? 0 },
                                set: { model.profile.dependents[index].otherClaimantDependents = $0 }
                            ),
                            in: 0...10
                        )
                        MoneyField(
                            title: "카드 사용액",
                            value: Binding(
                                get: { model.profile.dependents[index].otherClaimantCard ?? 0 },
                                set: { model.profile.dependents[index].otherClaimantCard = $0 }
                            ),
                            help: "상대방이 올해 쓴 신용·체크카드 합계예요.",
                            chips: [1_000_000, 10_000_000]
                        )
                        MoneyField(
                            title: "연금저축·IRP",
                            value: Binding(
                                get: { model.profile.dependents[index].otherClaimantPension ?? 0 },
                                set: { model.profile.dependents[index].otherClaimantPension = $0 }
                            ),
                            help: "상대방이 올해 넣은 연금저축·IRP 합계예요.",
                            chips: [1_000_000]
                        )
                    } header: {
                        Text("상대방의 다른 공제 (선택)")
                    } footer: {
                        Text("상대방에게 공제가 많으면 이미 낼 세금이 적어서 부모님 공제로 줄일 세금도 적어요.")
                    }

                    Section {
                        MoneyField(
                            title: "\(dependent.relation.title) 의료비",
                            value: Binding(
                                get: { model.profile.dependents[index].medicalExpense ?? 0 },
                                set: { model.profile.dependents[index].medicalExpense = $0 }
                            ),
                            help: "공제받는 사람만 이 가족의 의료비를 공제받을 수 있어서, 공제받는 쪽에 같이 넣어 비교해요.",
                            chips: [1_000_000]
                        )
                    } header: {
                        Text("함께 옮길 공제 (선택)")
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
                            if result.otherTaxBefore < 100_000 {
                                Label("상대방은 이미 낼 세금이 거의 없어요 (\(Money.won(result.otherTaxBefore))). 부모님 공제를 받아도 줄일 세금이 없어요.", systemImage: "exclamationmark.triangle.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.payment)
                            }
                            Label(recommendation(result), systemImage: "lightbulb.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.saving)
                            Text("공제받는 사람만 부모님 카드 사용액도 넣을 수 있어요. 의료비는 위에 넣으면 공제받는 쪽에 함께 계산해요.")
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
