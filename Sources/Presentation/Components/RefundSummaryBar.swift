import Domain
import SwiftUI

/// Big, friendly refund/payment number reused on Home and as a sticky bar in edit screens.
struct RefundAmountText: View {
    let refund: Int
    var font: Font = .system(size: 40, weight: .bold, design: .rounded)

    var body: some View {
        Text(Money.won(abs(refund)))
            .font(font)
            .monospacedDigit()
            .foregroundStyle(refund >= 0 ? Theme.refund : Theme.payment)
            .contentTransition(.numericText(value: Double(refund)))
            .animation(.snappy, value: refund)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
    }
}

struct RefundSummaryBar: View {
    let result: TaxResult
    var previous: Int?

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(result.refund >= 0 ? "예상 환급액" : "예상 추가 납부액")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                RefundAmountText(refund: result.refund, font: .title2.bold())
            }
            Spacer()
            if let previous, previous != result.refund {
                let delta = result.refund - previous
                Text((delta > 0 ? "+" : "") + Money.short(delta))
                    .font(.subheadline.bold())
                    .foregroundStyle(delta > 0 ? Theme.saving : Theme.payment)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill((delta > 0 ? Theme.saving : Theme.payment).opacity(0.12)))
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
        .accessibilityElement(children: .combine)
    }
}

/// Wraps an edit form with a live refund bar that shows how much this screen changed the result.
struct LiveResultContainer<Content: View>: View {
    @Environment(AppViewModel.self) private var model
    @State private var initialRefund: Int?
    @ViewBuilder var content: Content

    var body: some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                RefundSummaryBar(result: model.result, previous: initialRefund)
            }
            .onAppear {
                if initialRefund == nil { initialRefund = model.result.refund }
            }
    }
}
