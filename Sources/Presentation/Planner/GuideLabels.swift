import Domain
import SwiftUI

extension SpendingGuide.Kind {
    var title: String {
        switch self {
        case .hometown: "고향사랑기부"
        case .political: "정치후원금"
        case .pension: "연금저축·IRP"
        case .card: "신용·체크카드"
        case .cardExtra: "대중교통 (추가 한도)"
        case .rent: "월세"
        case .subscription: "주택청약저축"
        case .medical: "가족 의료비 (일반)"
        case .medicalSelf: "의료비 (본인·65세 이상·장애인)"
        case .insurance: "보장성 보험료"
        case .growthFund: "국민성장펀드"
        }
    }

    var icon: String {
        switch self {
        case .hometown: "gift.fill"
        case .political: "building.columns.fill"
        case .pension: "chart.line.uptrend.xyaxis"
        case .card: "creditcard.fill"
        case .cardExtra: "bus.fill"
        case .rent: "house.fill"
        case .subscription: "key.fill"
        case .medical: "cross.case.fill"
        case .medicalSelf: "heart.text.square.fill"
        case .insurance: "umbrella.fill"
        case .growthFund: "chart.bar.fill"
        }
    }

    var tint: Color {
        switch self {
        case .hometown: .teal
        case .political: .cyan
        case .pension: .green
        case .card: .indigo
        case .cardExtra: .blue
        case .rent: .orange
        case .subscription: .brown
        case .medical: .red
        case .medicalSelf: .purple
        case .insurance: .pink
        case .growthFund: .mint
        }
    }

    /// One-line "how to" shown under the numbers.
    var howTo: String {
        switch self {
        case .hometown:
            "10만원까지는 낸 만큼 거의 전부 돌려받고, 기부액의 30%를 답례품으로 받아요. 10만~20만원 구간은 40% 공제. '고향사랑e음'에서 주소지 외 지자체에 기부하세요."
        case .political:
            "선관위 '정치후원금센터'에서 10만원까지 내면 거의 전액을 세금에서 돌려받아요."
        case .pension:
            "연금저축 600만원 + IRP 포함 연 900만원까지 납입액의 13.2~16.5%를 돌려받아요. 55세 전 해지하면 기타소득세 16.5%가 붙으니 노후 자금으로만 넣으세요."
        case .card:
            "총급여의 25%까지는 공제가 없어요. 문턱까지는 혜택 좋은 신용카드, 넘은 뒤에는 공제율 30%인 체크카드·현금영수증을 쓰는 기준으로 계산했어요."
        case .cardExtra:
            "카드 기본 한도를 다 채운 뒤에도 대중교통·전통시장 사용분(40%)은 추가 한도만큼 더 공제돼요."
        case .rent:
            "무주택 세대주가 국민주택규모(85㎡) 이하 또는 기준시가 4억 이하 주택에 살 때, 연 1,000만원까지 15~17%를 돌려받아요. 전입신고가 필요해요."
        case .subscription:
            "무주택 세대주가 연 300만원까지 넣으면 40%를 소득공제받아요. 은행에 '무주택확인서'를 제출해야 해요."
        case .medical:
            "본인·65세 이상·장애인을 뺀 가족 의료비예요. 총급여의 3%를 넘게 쓴 금액부터 연 700만원까지 15% 공제돼요. 맞벌이면 급여가 적은 쪽으로 몰면 문턱이 낮아져요."
        case .medicalSelf:
            "본인, 65세 이상 부양가족, 장애인 의료비는 한도 없이 총급여 3% 초과분의 15%를 돌려받아요. 표시된 최대 금액은 낼 세금이 0원이 되는 지점이에요."
        case .insurance:
            "보장성 보험료 연 100만원까지 12%. 다른 특별공제와 합쳐 표준세액공제(13만원)보다 커야 효과가 있어요."
        case .growthFund:
            "2026년 신설. 3천만원까지 40%, 5천만원까지 20%, 7천만원까지 10% 소득공제. 3년 안에 해지하면 감면세액을 추징해요."
        }
    }
}

extension SpendingGuide.MoneyType {
    var label: String {
        switch self {
        case .living: "어차피 쓰는 생활비"
        case .savings: "내 돈으로 남는 저축"
        case .donation: "기부"
        case .expense: "필요할 때만"
        }
    }

    var color: Color {
        switch self {
        case .living: .indigo
        case .savings: .green
        case .donation: .teal
        case .expense: .gray
        }
    }
}
