import Charts
import Domain
import SwiftUI

struct GuideDetailView: View {
    @Environment(AppViewModel.self) private var model
    let kind: SpendingGuide.Kind
    @State private var spend: Double = 0
    @State private var didAppear = false

    private let useCase = EstimateSpendingPlanUseCase()

    private var guide: SpendingGuide? { model.plan.guides.first { $0.kind == kind } }

    var body: some View {
        if let guide {
            content(guide)
        } else {
            ContentUnavailableView("연봉을 먼저 넣어 주세요", systemImage: "wonsign.circle")
        }
    }

    private func content(_ guide: SpendingGuide) -> some View {
        let amount = Int(spend) / 10_000 * 10_000
        let saving = useCase.saving(kind, amount: amount, profile: model.profile, rules: model.rules)
        let sliderMax = Double(max(guide.curve.last?.spend ?? guide.fullBenefitAt, 10_000))

        return List {
            Section {
                HStack(spacing: 12) {
                    GuideIcon(kind: kind)
                    Text(guide.moneyType.label)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(guide.moneyType.color)
                }
                Grid(alignment: .leading, verticalSpacing: 8) {
                    if guide.startsAfter > 0 {
                        GridRow {
                            Text("혜택 시작").foregroundStyle(.secondary)
                            Text("\(Money.won(guide.startsAfter)) 넘게 쓴 금액부터").gridColumnAlignment(.leading)
                        }
                    }
                    GridRow {
                        Text("최대 혜택").foregroundStyle(.secondary)
                        Text("총 \(Money.won(guide.fullBenefitAt)) 쓸 때")
                    }
                    GridRow {
                        Text("돌려받는 돈").foregroundStyle(.secondary)
                        Text("최대 \(Money.won(guide.maxSaving))").bold().foregroundStyle(Theme.saving)
                    }
                    if guide.currentSpend > 0 {
                        GridRow {
                            Text("지금 입력").foregroundStyle(.secondary)
                            Text("\(Money.short(guide.currentSpend)) → \(Money.short(guide.currentSaving)) 절세")
                        }
                    }
                }
                .font(.subheadline)
                .monospacedDigit()
            }

            Section("얼마 쓰면 얼마 돌아올까") {
                Chart {
                    ForEach(guide.curve, id: \.spend) { point in
                        AreaMark(x: .value("쓴 돈", point.spend), y: .value("절세액", point.saving))
                            .foregroundStyle(kind.tint.opacity(0.15))
                        LineMark(x: .value("쓴 돈", point.spend), y: .value("절세액", point.saving))
                            .foregroundStyle(kind.tint)
                    }
                    if guide.startsAfter > 0 {
                        RuleMark(x: .value("혜택 시작", guide.startsAfter))
                            .foregroundStyle(.secondary)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                            .annotation(position: .top, alignment: .leading) { Text("시작").font(.caption2) }
                    }
                    RuleMark(x: .value("최대", guide.fullBenefitAt))
                        .foregroundStyle(Theme.saving)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                        .annotation(position: .top, alignment: .trailing) { Text("최대").font(.caption2) }
                    PointMark(x: .value("쓴 돈", amount), y: .value("절세액", saving))
                        .foregroundStyle(Theme.refund)
                        .symbolSize(80)
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { value in
                        AxisGridLine()
                        AxisValueLabel { if let v = value.as(Int.self) { Text(Money.short(v)) } }
                    }
                }
                .chartYAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { value in
                        AxisGridLine()
                        AxisValueLabel { if let v = value.as(Int.self) { Text(Money.short(v)) } }
                    }
                }
                .frame(height: 200)
                .padding(.vertical, 8)
                .accessibilityLabel("\(Money.short(guide.fullBenefitAt)) 쓸 때 최대 \(Money.short(guide.maxSaving)) 절세")

                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(Money.won(amount)) 쓰면")
                        Spacer()
                        Text("+" + Money.won(saving))
                            .font(.title3.bold())
                            .foregroundStyle(Theme.saving)
                            .contentTransition(.numericText())
                    }
                    .monospacedDigit()
                    Slider(value: $spend, in: 0...sliderMax, step: 10_000)
                        .tint(kind.tint)
                        .accessibilityValue("\(Money.short(amount)) 쓰면 \(Money.short(saving)) 절세")
                    if amount > guide.fullBenefitAt {
                        Text("\(Money.short(guide.fullBenefitAt))을 넘는 금액은 더 돌려받지 못해요.")
                            .font(.caption)
                            .foregroundStyle(Theme.payment)
                    } else if amount > 0 && amount <= guide.startsAfter {
                        Text("아직 문턱 전이에요. \(Money.short(guide.startsAfter - amount + 10_000)) 더 쓰면 혜택이 시작돼요.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Button {
                    var profile = model.profile
                    useCase.apply(kind, amount: amount, to: &profile, rules: model.rules)
                    model.profile = profile
                } label: {
                    Label("이 금액을 내 정보로 저장", systemImage: "square.and.arrow.down")
                }
                .disabled(amount == guide.currentSpend)
            }

            if kind == .card, let monthly = model.monthlyCardPlan {
                Section {
                    if monthly.isComplete {
                        Label("카드 공제를 이미 다 채웠어요. 남은 기간엔 편한 수단으로 쓰세요.", systemImage: "checkmark.seal.fill")
                            .font(.subheadline)
                            .foregroundStyle(Theme.saving)
                    } else {
                        ForEach(monthly.months) { month in
                            HStack(alignment: .firstTextBaseline) {
                                Text("\(month.month)월")
                                    .bold()
                                    .frame(width: 44, alignment: .leading)
                                VStack(alignment: .leading, spacing: 4) {
                                    if month.credit > 0 {
                                        Label("신용카드 \(Money.short(month.credit))", systemImage: "creditcard")
                                    }
                                    if month.debit > 0 {
                                        Label("체크카드·현금영수증 \(Money.short(month.debit))", systemImage: "banknote")
                                    }
                                }
                                Spacer()
                                Text(Money.short(month.total))
                                    .foregroundStyle(.secondary)
                            }
                            .font(.subheadline)
                            .monospacedDigit()
                        }
                    }
                } header: {
                    Text("월별 카드 계획")
                } footer: {
                    Text("문턱 \(Money.short(guide.startsAfter))까지는 어떤 카드든 공제가 없으니 혜택 많은 신용카드로, 넘은 뒤에는 공제율 30%인 체크카드·현금영수증으로 쓰세요. 전통시장·대중교통은 40%예요. 쓴 금액을 저장하면 계획이 다시 계산돼요.")
                }
            }

            Section("이렇게 하세요") {
                Text(kind.howTo)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                if let days = model.daysLeft, days > 0 {
                    Label("\(String(model.taxYear))년 12월 31일까지 쓴 금액만 반영돼요 (D-\(days))", systemImage: "calendar.badge.clock")
                        .font(.caption)
                        .foregroundStyle(Theme.payment)
                }
            }
        }
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !didAppear else { return }
            didAppear = true
            spend = Double(guide.currentSpend > 0 ? guide.currentSpend : guide.fullBenefitAt)
        }
    }
}
