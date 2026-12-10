import Domain
import SwiftUI

struct OnboardingView: View {
    @Environment(AppViewModel.self) private var model
    @State private var page = 0

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            VStack(spacing: 0) {
                TabView(selection: $page) {
                    intro.tag(0)
                    salary.tag(1)
                    family.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                .indexViewStyle(.page(backgroundDisplayMode: .always))
                .animation(.default, value: page)

                Button {
                    if page < 2 { page += 1 } else { model.hasCompletedOnboarding = true }
                } label: {
                    Text(page < 2 ? "다음" : "결과 보기")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(20)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("건너뛰기") { model.hasCompletedOnboarding = true }
                }
            }
        }
        .interactiveDismissDisabled()
    }

    private var intro: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "wonsign.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(Theme.refund.gradient)
            Text("13월의 월급,\n미리 챙겨볼까요?")
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)
            VStack(alignment: .leading, spacing: 12) {
                Label("\(String(model.taxYear))년 바뀐 세법을 반영해 환급액을 바로 계산", systemImage: "function")
                Label("12월 31일 전에 할 수 있는 절세 방법 추천", systemImage: "sparkles")
                Label("입력한 정보는 내 휴대폰에만 저장돼요", systemImage: "lock.shield")
            }
            .font(.callout)
            Spacer()
            Spacer()
        }
        .padding(24)
    }

    private var salary: some View {
        @Bindable var model = model
        return Form {
            Section {
                Text("올해 연봉이 얼마인가요?").font(.title2.bold())
                    .listRowBackground(Color.clear)
            }
            Section {
                MoneyField(title: "총급여", value: $model.profile.salary, chips: [1_000_000, 10_000_000])
            } footer: {
                Text("비과세 수당(식대 등)을 뺀 금액이 정확하지만, 연봉으로 넣어도 괜찮아요.")
            }
            Section {
                MoneyField(title: "이미 낸 소득세", value: $model.profile.prepaidIncomeTax)
                MonthlyHelper(title: "급여명세서의 월 소득세로 계산") { model.profile.prepaidIncomeTax = $0 }
            } footer: {
                Text("모르면 비워 두세요. 나중에 넣을 수 있어요.")
            }
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var family: some View {
        @Bindable var model = model
        return Form {
            Section {
                Text("함께 사는 가족이 있나요?").font(.title2.bold())
                    .listRowBackground(Color.clear)
            }
            Section {
                Toggle("배우자가 있어요", isOn: $model.profile.isMarried)
                if model.profile.isMarried {
                    Toggle("배우자 소득이 거의 없어요", isOn: $model.profile.hasSpouseDeduction)
                }
                Toggle("\(String(model.taxYear))년에 혼인신고 했어요", isOn: $model.profile.marriedThisYear)
                Stepper("자녀 \(model.profile.children.count)명", value: Binding(
                    get: { model.profile.children.count },
                    set: { newCount in
                        if newCount > model.profile.children.count {
                            model.profile.children.append(ChildInfo(birthYear: model.taxYear - 5, birthOrder: newCount))
                        } else if newCount < model.profile.children.count {
                            model.profile.children.removeLast()
                        }
                    }
                ), in: 0...10)
                Toggle("월세 살고 있어요", isOn: Binding(
                    get: { model.profile.isHomeless && model.profile.monthlyRentPaid > 0 },
                    set: { model.profile.monthlyRentPaid = $0 ? 6_000_000 : 0; if $0 { model.profile.isHomeless = true } }
                ))
            } footer: {
                Text("자녀 나이·월세 금액은 홈 화면에서 자세히 고칠 수 있어요.")
            }
            if model.profile.salary > 0 {
                Section {
                    RefundSummaryBar(result: model.result)
                        .listRowInsets(EdgeInsets())
                }
            }
        }
    }
}
