import Foundation

/// Finds actions that still lower this year's tax, and prices each one by re-running the calculator
/// on a modified profile (so every limit, threshold and 결정세액 floor is respected).
public struct GenerateSavingTipsUseCase: Sendable {
    public init() {}

    public func execute(profile: TaxProfile, rules: TaxRules) -> [SavingTip] {
        guard profile.salary > 0 else { return [] }
        let calculator = YearEndTaxCalculator(rules: rules)
        let base = calculator.calculate(profile)

        func saving(_ change: (inout TaxProfile) -> Void) -> Int {
            var modified = profile
            change(&modified)
            return base.totalTax - calculator.calculate(modified).totalTax
        }

        var tips: [SavingTip] = []

        if base.determinedTax == 0 {
            tips.append(SavingTip(
                kind: .noTaxLeft,
                title: "낼 세금이 이미 0원이에요",
                detail: "결정세액이 0원이라 공제를 더 받아도 환급액은 늘지 않아요. 맞벌이라면 의료비·카드 사용·부양가족 공제를 배우자 쪽으로 몰아주는 게 유리해요.",
                estimatedSaving: nil,
                needsActionThisYear: false
            ))
            return tips
        }

        // 연금저축·IRP 남은 한도
        let pensionRoom = rules.pension.totalCap - min(profile.pensionSavings, rules.pension.savingsCap) - profile.irp
        if pensionRoom > 0 {
            let s = saving { $0.irp += pensionRoom }
            if s > 0 {
                let rate = profile.salary <= rules.pension.salaryBoundary ? rules.pension.lowSalaryRate : rules.pension.highSalaryRate
                tips.append(SavingTip(
                    kind: .pension,
                    title: "연금저축·IRP 한도가 \(Money.short(pensionRoom)) 남았어요",
                    detail: "12월 31일까지 납입하면 납입액의 \(Money.percent(rate * 1.1))를 돌려받아요(지방세 포함). 연금저축은 600만원, IRP 포함 900만원까지 공제돼요. 55세 전에 해지하면 기타소득세 16.5%가 부과되니 장기 자금으로만 넣으세요.",
                    estimatedSaving: s,
                    needsActionThisYear: true
                ))
            }
        }

        // 고향사랑기부 20만원 구간
        if profile.hometownDonation < 200_000 {
            let target = profile.hometownDonation < 100_000 ? 100_000 : 200_000
            let s = saving { $0.hometownDonation = target }
            if s > 0 {
                let add = target - profile.hometownDonation
                tips.append(SavingTip(
                    kind: .hometown,
                    title: "고향사랑기부 \(Money.short(add)) 더 하기",
                    detail: target == 100_000
                        ? "10만원까지는 전액 세액공제(지방세 포함)되고, 기부액의 30%를 지역 답례품으로 받아요. 사실상 이득인 공제예요. 주민등록 주소지가 아닌 지자체에 '고향사랑e음'에서 기부할 수 있어요."
                        : "2026년부터 10만원 초과~20만원 구간 공제율이 15%에서 40%로 올랐어요. 답례품(30%)까지 받으면 20만원 기부 시 약 20만원어치가 돌아와요.",
                    estimatedSaving: s,
                    needsActionThisYear: true
                ))
            }
        }

        // 카드: 25% 문턱
        let threshold = base.cardThreshold
        let total = profile.card.total
        if total < threshold {
            tips.append(SavingTip(
                kind: .cardThreshold,
                title: "카드 공제 문턱까지 \(Money.short(threshold - total)) 남았어요",
                detail: "카드 공제는 총급여의 25%(\(Money.short(threshold)))를 넘게 쓴 금액부터 시작돼요. 문턱 전까지는 혜택 좋은 신용카드를, 문턱을 넘은 뒤에는 공제율이 2배인 체크카드·현금영수증을 쓰세요.",
                estimatedSaving: nil,
                needsActionThisYear: true
            ))
        } else if base.amount(of: .card) < base.cardBaseLimit {
            let step = 1_000_000
            let s = saving { $0.card.debit += step } - saving { $0.card.credit += step }
            if s > 0 {
                tips.append(SavingTip(
                    kind: .cardDebit,
                    title: "남은 결제는 체크카드로",
                    detail: "이미 카드 공제 문턱을 넘었어요. 앞으로 쓸 100만원을 신용카드(15%) 대신 체크카드·현금영수증(30%)으로 결제하면 이만큼 더 돌려받아요. 전통시장·대중교통은 결제수단과 관계없이 40%예요.",
                    estimatedSaving: s,
                    needsActionThisYear: true
                ))
            }
        }

        // 주택청약 소득공제
        if profile.isHomeless && profile.isHouseholdHead
            && profile.salary <= rules.housing.subscriptionSalaryLimit
            && profile.subscriptionSavings < rules.housing.subscriptionCap {
            let room = rules.housing.subscriptionCap - profile.subscriptionSavings
            let s = saving { $0.subscriptionSavings += room }
            if s > 0 {
                tips.append(SavingTip(
                    kind: .subscription,
                    title: "주택청약 납입 \(Money.short(room)) 더 하기",
                    detail: "무주택 세대주이고 총급여 7천만원 이하면 청약저축 납입액(연 300만원 한도)의 40%를 소득공제받아요. 은행에 '무주택확인서'를 내야 공제자료가 잡혀요.",
                    estimatedSaving: s,
                    needsActionThisYear: true
                ))
            }
        }

        // 월세 세액공제 누락
        if profile.isHomeless && profile.monthlyRentPaid == 0 && profile.salary <= rules.rent.salaryLimit {
            let example = 6_000_000
            let s = saving { $0.monthlyRentPaid = example }
            if s > 0 {
                tips.append(SavingTip(
                    kind: .rent,
                    title: "월세 살고 있다면 꼭 넣으세요",
                    detail: "총급여 8천만원 이하 무주택자는 월세의 15~17%(연 1,000만원 한도)를 세액공제받아요. 월 50만원이면 아래 금액만큼 줄어요. 집주인 동의 없이 임대차계약서·이체내역만으로 신청 가능하고, 2026년부터 주말부부는 각자 공제받을 수 있어요.",
                    estimatedSaving: s,
                    needsActionThisYear: false
                ))
            }
        }

        // 결혼세액공제 (2026년 혼인신고분이 마지막)
        if rules.marriageCreditAvailable && !profile.marriedThisYear && !profile.isMarried {
            let s = saving { $0.marriedThisYear = true }
            if s > 0 {
                tips.append(SavingTip(
                    kind: .marriage,
                    title: "결혼 예정이라면 12월 31일까지 혼인신고",
                    detail: "2026년 12월 31일까지 혼인신고하면 부부 각각 50만원 세액공제(생애 1회)를 받아요. 현행법상 올해가 마지막이에요. 단, 배우자 명의 주택이 있으면 월세·청약 공제가 사라질 수 있으니 함께 따져보세요.",
                    estimatedSaving: s,
                    needsActionThisYear: true
                ))
            }
        }

        if base.usedStandardCredit {
            tips.append(SavingTip(
                kind: .standardCredit,
                title: "표준세액공제(13만원)가 더 유리해요",
                detail: "입력하신 보험료·의료비·교육비·기부금·월세 공제 합계가 13만원보다 적어서 표준세액공제로 계산했어요. 영수증을 더 모으기 전에 이 금액을 넘을 수 있는지 확인해 보세요.",
                estimatedSaving: nil,
                needsActionThisYear: false
            ))
        }

        if profile.medicalGeneral + profile.medicalSelfAndSpecial > 0
            && profile.medicalGeneral + profile.medicalSelfAndSpecial < Int(Double(profile.salary) * rules.medical.thresholdRate) {
            tips.append(SavingTip(
                kind: .medicalSpouse,
                title: "의료비는 소득이 적은 배우자에게 몰아주세요",
                detail: "의료비는 총급여의 3%(\(Money.short(Int(Double(profile.salary) * rules.medical.thresholdRate))))를 넘어야 공제돼요. 맞벌이라면 문턱이 낮은 배우자 카드로 결제하는 게 유리해요. 안경·콘택트렌즈(1인 50만원), 산후조리원(200만원)도 의료비예요.",
                estimatedSaving: nil,
                needsActionThisYear: true
            ))
        }

        return tips.sorted { ($0.estimatedSaving ?? -1) > ($1.estimatedSaving ?? -1) }
    }
}
