import Domain
import SwiftUI

/// 맞벌이 부부가 카드·의료비·자녀 공제를 어떻게 나누면 세금 합계가 가장 적은지 보여줘요.
struct CoupleSplitSheet: View {
    @Environment(AppViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = model
        let profile = model.profile
        let medical = profile.medicalGeneral
        NavigationStack {
            Form {
                Section {
                    MoneyField(
                        title: "배우자 연봉",
                        value: Binding(
                            get: { model.profile.spouseSalary ?? 0 },
                            set: { model.profile.spouseSalary = $0 }
                        ),
                        help: "맞벌이 배우자의 총급여예요. 배우자의 다른 공제는 없다고 가정하고 계산해요.",
                        chips: [10_000_000]
                    )
                } footer: {
                    Text("카드·의료비·자녀 공제를 누가 받느냐에 따라 부부가 내는 세금 합계가 달라져요.")
                }

                if profile.card.total == 0 && medical == 0 && profile.children.isEmpty {
                    Section {
                        Text("카드 사용액, 의료비, 자녀를 먼저 넣으면 나누는 방법을 알려드려요.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } else if let salary = profile.spouseSalary, salary > 0,
                          let result = CoupleSplitUseCase().execute(profile: profile, spouseSalary: salary, rules: model.rules) {
                    Section {
                        if profile.card.total > 0 {
                            row("앞으로 쓸 카드", detail: "나 \(Money.short(result.myCard)) · 배우자 \(Money.short(result.spouseCard))")
                        }
                        if medical > 0 {
                            row("가족 의료비 \(Money.short(medical))", detail: side(result.medical))
                        }
                        if !profile.children.isEmpty {
                            row("자녀 \(profile.children.count)명 공제", detail: side(result.children))
                        }
                    } header: {
                        Text("추천 나누기")
                    }

                    Section {
                        Label(
                            result.saving > 0
                                ? "이렇게 나누면 모두 내가 받을 때보다 \(Money.won(result.saving)) 아껴요"
                                : "모두 내가 받는 게 가장 유리해요",
                            systemImage: "lightbulb.fill"
                        )
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.saving)
                        Text("부부 세금 합계 \(Money.won(result.bestTax)) (지방소득세 포함)")
                            .font(.footnote)
                            .monospacedDigit()
                        Text("카드는 카드 명의자만 공제받아요. 이미 결제한 금액은 옮길 수 없으니, 카드 나누기는 남은 기간과 내년에 어느 카드로 쓸지 정하는 참고로 보세요. 자녀 의료비는 자녀를 공제받는 사람만 받을 수 있어서 함께 옮겨요. 본인·65세 이상·장애인 의료비는 그대로 내 쪽에 둬요.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        if !profile.children.isEmpty && !CoupleSplitUseCase().canMoveChildren(profile, rules: model.rules) {
                            Text("6세 이하·장애인 자녀 의료비가 본인 의료비와 한 칸에 있어서, 자녀 공제는 옮기지 않고 계산했어요.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("맞벌이 공제 나누기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("완료") { dismiss() }
                }
            }
        }
    }

    private func row(_ title: String, detail: String) -> some View {
        HStack {
            Text(title).font(.subheadline)
            Spacer()
            Text(detail)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Theme.saving)
        }
        .accessibilityElement(children: .combine)
    }

    private func side(_ side: CoupleSplitUseCase.Side) -> String {
        side == .me ? "내가 받기" : "배우자가 받기"
    }
}
