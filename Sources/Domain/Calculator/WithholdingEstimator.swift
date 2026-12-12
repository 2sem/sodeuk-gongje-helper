import Foundation

/// 기납부세액 추정: 회사가 근로소득 간이세액표(100%)대로 매달 원천징수했다고 보고 계산해요.
public extension YearEndTaxCalculator {
    var withholding: TaxRules.Withholding { rules.withholding ?? .year2026 }

    /// 1년 치 원천징수 소득세 추정액 (지방소득세 제외).
    func estimatedPrepaidIncomeTax(_ p: TaxProfile) -> Int {
        let salary = max(0, p.salary)
        guard salary > 0 else { return 0 }
        return monthlyWithholding(
            monthlySalary: salary / 12,
            family: withholdingFamilyCount(p),
            children: withholdingChildCount(p)
        ) * 12
    }

    /// 공제대상가족 수: 본인 + 공제받는 배우자 + 자녀 + 부양가족.
    func withholdingFamilyCount(_ p: TaxProfile) -> Int {
        1 + (p.hasSpouseDeduction ? 1 : 0) + p.children.count + p.dependents.count
    }

    /// 8세 이상 20세 이하 자녀 수.
    func withholdingChildCount(_ p: TaxProfile) -> Int {
        let w = withholding
        return p.children.filter { (w.childMinAge...w.childMaxAge).contains(rules.taxYear - $0.birthYear) }.count
    }

    /// 간이세액표의 월 원천징수 소득세 (10원 미만 버림, 소액부징수 반영).
    func monthlyWithholding(monthlySalary: Int, family: Int, children: Int = 0) -> Int {
        let w = withholding
        let family = max(1, family)
        let tax: Int
        if monthlySalary >= w.highSalaryFrom {
            let base = tableTax(monthlySalary: Double(w.highSalaryFrom), family: family)
            let tier = w.highSalaryTiers.last { monthlySalary > $0.over }
            let extra = tier.map { Double($0.add) + Double(monthlySalary - $0.over) * $0.factor * $0.rate } ?? 0
            tax = base + Int(extra)
        } else {
            tax = tableTax(monthlySalary: bracketMidpoint(monthlySalary), family: family)
        }
        let reduction: Int
        switch children {
        case ..<1: reduction = 0
        case 1, 2: reduction = w.childReductions[min(children, w.childReductions.count) - 1]
        default: reduction = (w.childReductions.last ?? 0) + (children - 2) * w.childReductionPerExtra
        }
        let monthly = max(0, tax - reduction) / 10 * 10
        return monthly < w.minimumWithholding ? 0 : monthly
    }

    /// The table lists 월급여 in 5천원 (150만원 미만), 1만원 (300만원 미만), 2만원 steps and uses each row's midpoint.
    private func bracketMidpoint(_ monthly: Int) -> Double {
        let step = monthly < 1_500_000 ? 5_000 : monthly < 3_000_000 ? 10_000 : 20_000
        return Double(monthly / step * step) + Double(step) / 2
    }

    private func tableTax(monthlySalary: Double, family: Int) -> Int {
        let w = withholding
        let salary = Int(monthlySalary * 12)
        let eid = min(rules.earnedIncomeDeduction.apply(to: salary), rules.earnedIncomeDeductionCap)
        let pensionBase = min(max(monthlySalary, Double(w.pensionMonthlyFloor)), Double(w.pensionMonthlyCap))
        let pension = Int(pensionBase * w.pensionRate) * 12
        let taxBase = max(0, salary - eid - family * rules.personal.basic - pension - specialDeduction(salary: salary, family: family))
        let calculated = rules.incomeTax.apply(to: taxBase)
        let credit = min(w.earnedIncomeCredit.schedule.apply(to: calculated), w.earnedIncomeCredit.limit(forSalary: salary))
        return max(0, calculated - credit) / 12
    }

    private func specialDeduction(salary: Int, family: Int) -> Int {
        let w = withholding
        guard let band = w.specialDeduction.first(where: { salary <= ($0.salaryUpTo ?? Int.max) }) else { return 0 }
        let i = min(family, 3) - 1
        var amount = Double(band.fixed[i]) + Double(salary) * band.rates[i]
        amount -= Double(max(0, salary - band.reductionOver)) * band.reductionRate
        if family >= 3 {
            amount += Double(max(0, salary - w.largeFamilyExtraOver)) * w.largeFamilyExtraRate
        }
        return Int(amount)
    }
}
