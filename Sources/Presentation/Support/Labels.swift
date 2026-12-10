import Domain
import SwiftUI

extension DeductionKind {
    var title: String {
        switch self {
        case .personalBasic: "기본공제 (본인·가족)"
        case .personalAdditional: "추가공제 (경로·장애인 등)"
        case .nationalPension: "국민연금"
        case .socialInsurance: "건강·고용보험"
        case .housingFund: "주택자금"
        case .subscription: "주택청약"
        case .card: "신용카드 등"
        case .growthFund: "국민성장펀드"
        case .earnedIncomeCredit: "근로소득세액공제"
        case .childCredit: "자녀"
        case .birthCredit: "출산·입양"
        case .marriageCredit: "결혼"
        case .pensionCredit: "연금저축·IRP"
        case .insuranceCredit: "보장성보험"
        case .medicalCredit: "의료비"
        case .educationCredit: "교육비"
        case .donationCredit: "기부금"
        case .hometownCredit: "고향사랑기부"
        case .politicalCredit: "정치자금기부"
        case .rentCredit: "월세"
        case .standardCredit: "표준세액공제"
        }
    }
}

extension SchoolLevel {
    var title: String {
        switch self {
        case .none: "해당 없음"
        case .preschool: "취학 전 (어린이집·유치원·학원)"
        case .school: "초·중·고"
        case .university: "대학생"
        }
    }
}

extension DependentInfo.Relation {
    var title: String {
        switch self {
        case .parent: "부모·조부모"
        case .sibling: "형제자매"
        case .other: "기타 (위탁아동 등)"
        }
    }
}

extension MortgageType {
    var title: String {
        switch self {
        case .longFixedNoGrace: "15년 이상 · 고정금리 + 비거치 (2,000만원)"
        case .longFixedOrNoGrace: "15년 이상 · 고정금리 또는 비거치 (1,800만원)"
        case .longOther: "15년 이상 · 그 밖 (800만원)"
        case .midFixedOrNoGrace: "10~15년 · 고정금리 또는 비거치 (600만원)"
        }
    }
}

enum Theme {
    static let refund = Color(red: 0.19, green: 0.42, blue: 0.96)
    static let payment = Color(red: 0.95, green: 0.45, blue: 0.2)
    static let saving = Color(red: 0.1, green: 0.65, blue: 0.45)
    static let cardBackground = Color(.secondarySystemGroupedBackground)
}
