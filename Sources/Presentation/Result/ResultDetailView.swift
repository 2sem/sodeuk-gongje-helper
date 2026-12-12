import Domain
import SwiftUI

struct ResultDetailView: View {
    @Environment(AppViewModel.self) private var model

    var body: some View {
        let r = model.result
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(r.refund >= 0 ? "예상 환급액" : "예상 추가 납부액").foregroundStyle(.secondary)
                    RefundAmountText(refund: r.refund)
                    Text("지방소득세 포함 · 한계세율 \(Money.percent(r.marginalRate * 1.1))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }

            Section("① 소득") {
                Row(title: "총급여", amount: r.salary)
                Row(title: "근로소득공제", amount: -r.earnedIncomeDeduction)
                Row(title: "근로소득금액", amount: r.earnedIncome, bold: true)
            }

            Section {
                ForEach(r.incomeDeductions) { Row(title: $0.kind.title, amount: -$0.amount) }
                Row(title: "과세표준", amount: r.taxBase, bold: true)
            } header: {
                Text("② 소득공제 — 세금 매길 소득을 줄여요")
            } footer: {
                Text("소득공제 100만원은 내 한계세율(\(Money.percent(r.marginalRate * 1.1)))만큼, 약 \(Money.short(Int(1_000_000 * r.marginalRate * 1.1)))의 세금을 줄여요.")
            }

            Section("③ 산출세액") {
                Row(title: "과세표준 × 세율", amount: r.calculatedTax, bold: true)
            }

            Section {
                ForEach(r.taxCredits) { Row(title: $0.kind.title, amount: -$0.amount) }
                Row(title: "결정세액", amount: r.determinedTax, bold: true)
                Row(title: "지방소득세 (10%)", amount: r.localTax)
            } header: {
                Text("④ 세액공제 — 세금에서 바로 빼요")
            } footer: {
                if r.usedStandardCredit {
                    Text("항목별 특별공제보다 표준세액공제(13만원)가 유리해서 자동으로 선택했어요.")
                }
            }

            Section("⑤ 정산") {
                Row(title: "올해 낼 세금", amount: r.totalTax)
                Row(title: r.isPrepaidEstimated ? "이미 낸 세금 (추정, 지방세 포함)" : "이미 낸 세금 (지방세 포함)", amount: r.prepaidIncomeTax + r.prepaidIncomeTax / 10)
                Row(title: r.refund >= 0 ? "돌려받을 돈" : "더 낼 돈", amount: abs(r.refund), bold: true)
            }

            Section {
                Text("이 결과는 \(String(r.taxYear))년 귀속 세법(규칙 버전 \(model.rules.version))을 바탕으로 한 추정치예요. 실제 금액은 회사 연말정산 결과와 다를 수 있어요.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("계산 내역")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct Row: View {
    let title: String
    let amount: Int
    var bold = false

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Text(amount < 0 ? "− " + Money.won(-amount) : Money.won(amount))
                .monospacedDigit()
                .foregroundStyle(amount < 0 ? .secondary : .primary)
        }
        .fontWeight(bold ? .semibold : .regular)
    }
}
