import SwiftUI

/// One intro page. Salary and family are entered on the main screen, so nothing is asked twice.
struct OnboardingView: View {
    @Environment(AppViewModel.self) private var model

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "wonsign.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(Theme.refund.gradient)
            Text("13월의 월급,\n미리 챙겨볼까요?")
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)
            VStack(alignment: .leading, spacing: 12) {
                Label("연봉만 넣으면 어디에 얼마를 써야 돌려받는지 알려드려요", systemImage: "wonsign.circle")
                Label("\(String(model.taxYear))년 바뀐 세법으로 환급액을 바로 계산해요", systemImage: "function")
                Label("입력한 정보는 내 휴대폰에만 저장돼요", systemImage: "lock.shield")
            }
            .font(.callout)
            Spacer()
            Spacer()
            Button {
                model.hasCompletedOnboarding = true
            } label: {
                Text("시작하기")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(24)
        .interactiveDismissDisabled()
    }
}
