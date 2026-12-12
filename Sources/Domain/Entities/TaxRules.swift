import Foundation

/// All numeric parameters of the 연말정산 calculation for one 귀속연도.
/// Bundled defaults live in `TaxRules.year2026`; newer values can be delivered remotely (Supabase)
/// so that law changes don't require an app release.
public struct TaxRules: Codable, Equatable, Sendable {
    public var taxYear: Int
    public var version: Int
    /// JSON format version. Rows newer than `TaxRules.supportedSchemaVersion` are skipped by this app.
    public var schemaVersion: Int? = nil

    public var incomeTax: ProgressiveSchedule
    public var earnedIncomeDeduction: ProgressiveSchedule
    public var earnedIncomeDeductionCap: Int
    public var personal: Personal
    public var earnedIncomeCredit: EarnedIncomeCredit
    public var card: Card
    public var housing: Housing
    public var comprehensiveDeductionCap: Int
    public var child: Child
    public var marriageCredit: Int
    public var marriageCreditAvailable: Bool
    public var pension: Pension
    public var insurance: Insurance
    public var medical: Medical
    public var education: Education
    public var donation: Donation
    public var rent: Rent
    public var standardCredit: Int
    public var growthFund: ProgressiveSchedule
    public var localTaxRate: Double
    public var socialInsurance: SocialInsurance
    /// 근로소득 간이세액표. Older remote rows without it fall back to `Withholding.year2026`.
    public var withholding: Withholding? = nil

    public struct Personal: Codable, Equatable, Sendable {
        public var basic: Int
        public var elderly: Int
        public var elderlyAge: Int
        public var disabled: Int
        public var womanHead: Int
        public var womanHeadIncomeLimit: Int
        public var singleParent: Int
        public var childMaxAge: Int
        public var parentMinAge: Int
    }

    public struct EarnedIncomeCredit: Codable, Equatable, Sendable {
        public var schedule: ProgressiveSchedule
        /// (salaryUpTo, startLimit, slope, floor) segments of the credit limit.
        public var limits: [LimitSegment]

        public struct LimitSegment: Codable, Equatable, Sendable {
            public var salaryFrom: Int
            public var salaryUpTo: Int?
            public var limitAtStart: Int
            public var slope: Double
            public var floor: Int
        }

        public func limit(forSalary salary: Int) -> Int {
            guard let segment = limits.first(where: { salary <= ($0.salaryUpTo ?? Int.max) }) else {
                return limits.last?.floor ?? 0
            }
            let reduced = Double(segment.limitAtStart) - Double(max(0, salary - segment.salaryFrom)) * segment.slope
            return max(segment.floor, Int(reduced.rounded(.down)))
        }
    }

    public struct Card: Codable, Equatable, Sendable {
        public var thresholdRate: Double
        public var creditRate: Double
        public var debitRate: Double
        public var cultureRate: Double
        public var marketRate: Double
        public var transitRate: Double
        public var salaryBoundary: Int
        public var baseLimitLow: Int
        public var baseLimitHigh: Int
        public var perChildLow: Int
        public var perChildHigh: Int
        public var maxBonusChildren: Int
        public var extraLimitLow: Int
        public var extraLimitHigh: Int
    }

    public struct Housing: Codable, Equatable, Sendable {
        public var subscriptionRate: Double
        public var subscriptionCap: Int
        public var subscriptionSalaryLimit: Int
        public var leaseLoanRate: Double
        public var leaseAndSubscriptionCap: Int
    }

    public struct Child: Codable, Equatable, Sendable {
        public var minAge: Int
        public var excludedBirthYears: [Int]
        public var first: Int
        public var second: Int
        public var additional: Int
        /// 출산·입양 세액공제 by birth order (1st, 2nd, 3rd+).
        public var birth: [Int]
    }

    public struct Pension: Codable, Equatable, Sendable {
        public var savingsCap: Int
        public var totalCap: Int
        public var salaryBoundary: Int
        public var lowSalaryRate: Double
        public var highSalaryRate: Double
    }

    public struct Insurance: Codable, Equatable, Sendable {
        public var rate: Double
        public var disabledRate: Double
        public var cap: Int
    }

    public struct Medical: Codable, Equatable, Sendable {
        public var thresholdRate: Double
        public var rate: Double
        public var generalCap: Int
        public var prematureRate: Double
        public var infertilityRate: Double
    }

    public struct Education: Codable, Equatable, Sendable {
        public var rate: Double
        public var schoolCap: Int
        public var universityCap: Int
    }

    public struct Donation: Codable, Equatable, Sendable {
        public var hometown: ProgressiveSchedule
        public var hometownCap: Int
        public var political: ProgressiveSchedule
        public var general: ProgressiveSchedule
        public var generalIncomeLimitRate: Double
    }

    public struct Rent: Codable, Equatable, Sendable {
        public var salaryLimit: Int
        public var boundary: Int
        public var lowSalaryRate: Double
        public var highSalaryRate: Double
        public var cap: Int
    }

    /// Employee-side rates used only to pre-fill 4대보험 estimates; users can edit the result.
    public struct SocialInsurance: Codable, Equatable, Sendable {
        public var nationalPensionRate: Double
        public var nationalPensionMonthlyCap: Int
        public var healthRate: Double
        public var longTermCareRate: Double
        public var employmentRate: Double
    }
}

public extension TaxRules {
    /// 2026년 귀속 (2027년 1~2월 연말정산) 기준.
    /// Sources: 소득세법(법률 제21221호, 제21548호), 조세특례제한법 제126조의2·제91조의28, 국세청 2026 연말정산 미리보기 안내.
    static let year2026 = TaxRules(
        taxYear: 2026,
        version: 1,
        incomeTax: ProgressiveSchedule([
            .init(upTo: 14_000_000, rate: 0.06),
            .init(upTo: 50_000_000, rate: 0.15),
            .init(upTo: 88_000_000, rate: 0.24),
            .init(upTo: 150_000_000, rate: 0.35),
            .init(upTo: 300_000_000, rate: 0.38),
            .init(upTo: 500_000_000, rate: 0.40),
            .init(upTo: 1_000_000_000, rate: 0.42),
            .init(upTo: nil, rate: 0.45),
        ]),
        earnedIncomeDeduction: ProgressiveSchedule([
            .init(upTo: 5_000_000, rate: 0.70),
            .init(upTo: 15_000_000, rate: 0.40),
            .init(upTo: 45_000_000, rate: 0.15),
            .init(upTo: 100_000_000, rate: 0.05),
            .init(upTo: nil, rate: 0.02),
        ]),
        earnedIncomeDeductionCap: 20_000_000,
        personal: .init(
            basic: 1_500_000,
            elderly: 1_000_000,
            elderlyAge: 70,
            disabled: 2_000_000,
            womanHead: 500_000,
            womanHeadIncomeLimit: 30_000_000,
            singleParent: 1_000_000,
            childMaxAge: 20,
            parentMinAge: 60
        ),
        earnedIncomeCredit: .init(
            schedule: ProgressiveSchedule([
                .init(upTo: 1_300_000, rate: 0.55),
                .init(upTo: nil, rate: 0.30),
            ]),
            limits: [
                .init(salaryFrom: 0, salaryUpTo: 33_000_000, limitAtStart: 740_000, slope: 0, floor: 740_000),
                .init(salaryFrom: 33_000_000, salaryUpTo: 70_000_000, limitAtStart: 740_000, slope: 0.008, floor: 660_000),
                .init(salaryFrom: 70_000_000, salaryUpTo: 120_000_000, limitAtStart: 660_000, slope: 0.5, floor: 500_000),
                .init(salaryFrom: 120_000_000, salaryUpTo: nil, limitAtStart: 500_000, slope: 0.5, floor: 200_000),
            ]
        ),
        card: .init(
            thresholdRate: 0.25,
            creditRate: 0.15,
            debitRate: 0.30,
            cultureRate: 0.30,
            marketRate: 0.40,
            transitRate: 0.40,
            salaryBoundary: 70_000_000,
            baseLimitLow: 3_000_000,
            baseLimitHigh: 2_500_000,
            perChildLow: 500_000,
            perChildHigh: 250_000,
            maxBonusChildren: 2,
            extraLimitLow: 3_000_000,
            extraLimitHigh: 2_000_000
        ),
        housing: .init(
            subscriptionRate: 0.40,
            subscriptionCap: 3_000_000,
            subscriptionSalaryLimit: 70_000_000,
            leaseLoanRate: 0.40,
            leaseAndSubscriptionCap: 4_000_000
        ),
        comprehensiveDeductionCap: 25_000_000,
        child: .init(
            minAge: 9,
            excludedBirthYears: [2017],
            first: 250_000,
            second: 300_000,
            additional: 400_000,
            birth: [300_000, 500_000, 700_000]
        ),
        marriageCredit: 500_000,
        marriageCreditAvailable: true,
        pension: .init(
            savingsCap: 6_000_000,
            totalCap: 9_000_000,
            salaryBoundary: 55_000_000,
            lowSalaryRate: 0.15,
            highSalaryRate: 0.12
        ),
        insurance: .init(rate: 0.12, disabledRate: 0.15, cap: 1_000_000),
        medical: .init(
            thresholdRate: 0.03,
            rate: 0.15,
            generalCap: 7_000_000,
            prematureRate: 0.20,
            infertilityRate: 0.30
        ),
        education: .init(rate: 0.15, schoolCap: 3_000_000, universityCap: 9_000_000),
        donation: .init(
            hometown: ProgressiveSchedule([
                .init(upTo: 100_000, rate: 100.0 / 110.0),
                .init(upTo: 200_000, rate: 0.40),
                .init(upTo: nil, rate: 0.15),
            ]),
            hometownCap: 20_000_000,
            political: ProgressiveSchedule([
                .init(upTo: 100_000, rate: 100.0 / 110.0),
                .init(upTo: 30_000_000, rate: 0.15),
                .init(upTo: nil, rate: 0.25),
            ]),
            general: ProgressiveSchedule([
                .init(upTo: 10_000_000, rate: 0.15),
                .init(upTo: nil, rate: 0.30),
            ]),
            generalIncomeLimitRate: 0.30
        ),
        rent: .init(
            salaryLimit: 80_000_000,
            boundary: 55_000_000,
            lowSalaryRate: 0.17,
            highSalaryRate: 0.15,
            cap: 10_000_000
        ),
        standardCredit: 130_000,
        growthFund: ProgressiveSchedule([
            .init(upTo: 30_000_000, rate: 0.40),
            .init(upTo: 50_000_000, rate: 0.20),
            .init(upTo: 70_000_000, rate: 0.10),
            .init(upTo: nil, rate: 0),
        ]),
        localTaxRate: 0.10,
        socialInsurance: .init(
            nationalPensionRate: 0.0475,
            nationalPensionMonthlyCap: 6_480_000,
            healthRate: 0.03595,
            longTermCareRate: 0.004724,
            employmentRate: 0.009
        ),
        withholding: .year2026
    )
}

public extension TaxRules {
    /// Parameters that reproduce 소득세법 시행령 [별표 2] 근로소득 간이세액표.
    /// The table uses its own 연금보험료·근로소득세액공제 assumptions, which differ from the year-end ones.
    struct Withholding: Codable, Equatable, Sendable {
        public var pensionRate: Double
        public var pensionMonthlyFloor: Int
        public var pensionMonthlyCap: Int
        public var earnedIncomeCredit: EarnedIncomeCredit
        /// 특별소득공제·특별세액공제 일부, by 총급여 band.
        public var specialDeduction: [SpecialDeductionBand]
        /// 공제대상가족 3명 이상: 총급여 중 이 금액을 넘는 부분의 `largeFamilyExtraRate`를 더 공제.
        public var largeFamilyExtraOver: Int
        public var largeFamilyExtraRate: Double
        /// 8~20세 자녀 1명, 2명일 때 월 세액에서 빼는 금액. 3명부터는 1명당 `childReductionPerExtra`.
        public var childReductions: [Int]
        public var childReductionPerExtra: Int
        public var childMinAge: Int
        public var childMaxAge: Int
        /// 월급여 이 금액부터는 표 대신 `highSalaryTiers` 계산식을 써요.
        public var highSalaryFrom: Int
        public var highSalaryTiers: [HighSalaryTier]
        /// 소액부징수: 월 세액이 이 금액 미만이면 떼지 않아요.
        public var minimumWithholding: Int

        public struct SpecialDeductionBand: Codable, Equatable, Sendable {
            public var salaryUpTo: Int?
            /// [가족 1명, 2명, 3명 이상]
            public var fixed: [Int]
            public var rates: [Double]
            /// 총급여 중 `reductionOver`를 넘는 금액의 `reductionRate`만큼 빼요.
            public var reductionOver: Int
            public var reductionRate: Double
        }

        public struct HighSalaryTier: Codable, Equatable, Sendable {
            public var over: Int
            public var add: Int
            public var rate: Double
            /// 초과 금액에 곱하는 비율 (98% 구간).
            public var factor: Double
        }

        public static let year2026 = Withholding(
            pensionRate: 0.045,
            pensionMonthlyFloor: 400_000,
            pensionMonthlyCap: 4_490_000,
            earnedIncomeCredit: .init(
                schedule: ProgressiveSchedule([
                    .init(upTo: 500_000, rate: 0.55),
                    .init(upTo: nil, rate: 0.30),
                ]),
                limits: [
                    .init(salaryFrom: 0, salaryUpTo: 33_000_000, limitAtStart: 740_000, slope: 0, floor: 740_000),
                    .init(salaryFrom: 33_000_000, salaryUpTo: 55_000_000, limitAtStart: 660_000, slope: 0, floor: 660_000),
                    .init(salaryFrom: 55_000_000, salaryUpTo: 70_000_000, limitAtStart: 630_000, slope: 0, floor: 630_000),
                    .init(salaryFrom: 70_000_000, salaryUpTo: nil, limitAtStart: 630_000, slope: 0.5, floor: 500_000),
                ]
            ),
            specialDeduction: [
                .init(salaryUpTo: 30_000_000, fixed: [3_100_000, 3_600_000, 5_000_000], rates: [0.04, 0.04, 0.07], reductionOver: 0, reductionRate: 0),
                .init(salaryUpTo: 45_000_000, fixed: [3_100_000, 3_600_000, 5_000_000], rates: [0.04, 0.04, 0.07], reductionOver: 30_000_000, reductionRate: 0.05),
                .init(salaryUpTo: 70_000_000, fixed: [3_100_000, 3_600_000, 5_000_000], rates: [0.015, 0.02, 0.05], reductionOver: 0, reductionRate: 0),
                .init(salaryUpTo: nil, fixed: [3_100_000, 3_600_000, 5_000_000], rates: [0.005, 0.01, 0.03], reductionOver: 0, reductionRate: 0),
            ],
            largeFamilyExtraOver: 40_000_000,
            largeFamilyExtraRate: 0.04,
            childReductions: [20_830, 45_830],
            childReductionPerExtra: 33_330,
            childMinAge: 8,
            childMaxAge: 20,
            highSalaryFrom: 10_000_000,
            highSalaryTiers: [
                .init(over: 10_000_000, add: 25_000, rate: 0.35, factor: 0.98),
                .init(over: 14_000_000, add: 1_397_000, rate: 0.38, factor: 0.98),
                .init(over: 28_000_000, add: 6_610_600, rate: 0.40, factor: 0.98),
                .init(over: 30_000_000, add: 7_394_600, rate: 0.40, factor: 1),
                .init(over: 45_000_000, add: 13_394_600, rate: 0.42, factor: 1),
                .init(over: 87_000_000, add: 31_034_600, rate: 0.45, factor: 1),
            ],
            minimumWithholding: 1_000
        )
    }
}
