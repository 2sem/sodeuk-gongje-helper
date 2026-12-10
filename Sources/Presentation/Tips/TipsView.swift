import Domain
import SwiftUI

struct TipsView: View {
    @Environment(AppViewModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let days = model.daysLeft {
                    Text("\(String(model.taxYear))년이 \(days)일 남았어요. 12월 31일까지 해야 올해 공제에 들어가는 것부터 정리했어요.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                ForEach(model.tips) { tip in
                    TipCard(tip: tip)
                }
                if model.tips.isEmpty {
                    ContentUnavailableView("총급여를 먼저 넣어 주세요", systemImage: "sparkles", description: Text("입력한 내용에 맞춰 절세 팁을 찾아드려요."))
                }
                Text("예상 절세액은 입력값으로 세금을 다시 계산해 나온 차이예요(지방소득세 포함).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("절세 팁")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct TipCard: View {
    let tip: SavingTip

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text(tip.title).font(.headline)
                Spacer()
                if let saving = tip.estimatedSaving {
                    Text("+" + Money.short(saving))
                        .font(.headline)
                        .monospacedDigit()
                        .foregroundStyle(Theme.saving)
                }
            }
            Text(tip.detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if tip.needsActionThisYear {
                Label("12월 31일까지", systemImage: "calendar.badge.clock")
                    .font(.caption.bold())
                    .foregroundStyle(Theme.payment)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.cardBackground))
        .accessibilityElement(children: .combine)
    }
}
