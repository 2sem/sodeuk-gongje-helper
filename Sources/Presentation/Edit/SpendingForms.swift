import Domain
import SwiftUI

struct CardForm: View {
    @Environment(AppViewModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let result = model.result
        let total = model.profile.card.total
        let lowSalary = model.profile.salary <= model.rules.card.salaryBoundary
        Form {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("공제 문턱 (총급여 25%)")
                        Spacer()
                        Text("\(Money.short(total)) / \(Money.short(result.cardThreshold))")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    .font(.subheadline)
                    ProgressView(value: Double(min(total, max(result.cardThreshold, 1))), total: Double(max(result.cardThreshold, 1)))
                        .tint(total >= result.cardThreshold ? Theme.saving : .accentColor)
                    HStack {
                        Text("공제 한도")
                        Spacer()
                        Text("\(Money.short(result.amount(of: .card))) / \(Money.short(result.cardBaseLimit))")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    .font(.subheadline)
                    ProgressView(value: Double(min(result.amount(of: .card), result.cardBaseLimit)), total: Double(max(result.cardBaseLimit, 1)))
                        .tint(Theme.refund)
                    Text(total < result.cardThreshold
                         ? "문턱까지 \(Money.short(result.cardThreshold - total)) 남았어요. 그 전까지는 혜택 좋은 신용카드가 유리해요."
                         : "문턱을 넘었어요! 이제부터는 공제율 2배인 체크카드·현금영수증이 유리해요.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }

            Section {
                MoneyField(title: "신용카드", value: $model.profile.card.credit, help: "공제율 15%. 전통시장·대중교통·도서공연 사용분은 아래 칸에 따로 넣어 주세요(중복 금지).")
                MoneyField(title: "체크카드·현금영수증", value: $model.profile.card.debit, help: "공제율 30%. 제로페이, 실명 선불카드도 포함돼요.")
                MoneyField(title: "전통시장", value: $model.profile.card.market, help: "결제수단과 관계없이 40%. 온누리상품권도 포함돼요.")
                MoneyField(title: "대중교통", value: $model.profile.card.transit, help: "버스·지하철·기차·고속버스 등. 결제수단과 관계없이 40%.")
                if lowSalary {
                    MoneyField(title: "도서·공연·영화·헬스장", value: $model.profile.card.culture, help: "총급여 7천만원 이하만 30%. 도서·신문·공연·박물관·미술관·영화, 2025년 7월부터 수영장·헬스장 이용료도 포함돼요(PT 등 강습비는 50%만).")
                }
            } header: {
                Text("올해 사용액")
            } footer: {
                Text(verbatim: "홈택스 미리보기에서 1~9월 사용액을 확인하고 10~12월 예상액을 더하면 돼요. 아파트 관리비·통신비·보험료·세금·해외 결제·상품권 구입은 제외돼요.")
            }
        }
    }
}

struct HousingForm: View {
    @Environment(AppViewModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                Toggle("12월 31일 기준 무주택", isOn: $model.profile.isHomeless)
                Toggle("세대주예요", isOn: $model.profile.isHouseholdHead)
            } footer: {
                Text("세대원 전원이 집이 없어야 무주택이에요. 배우자 명의 주택이 있으면 무주택이 아니에요.")
            }

            if model.profile.isHomeless {
                Section {
                    MoneyField(title: "올해 낸 월세", value: $model.profile.monthlyRentPaid, help: "총급여 8천만원 이하 무주택 세대주(요건 갖춘 세대원·주말부부 배우자 포함)라면 월세의 15~17%(연 1,000만원 한도)를 세액공제받아요.\n\n필요 서류: 임대차계약서 사본, 주민등록등본, 월세 이체 내역. 전입신고가 되어 있어야 하고 확정일자는 필요 없어요. 국민주택규모(85㎡) 이하 또는 기준시가 4억원 이하 주택이어야 해요.")
                    MonthlyHelper(title: "월 금액으로 계산하기") { model.profile.monthlyRentPaid = $0 }
                } header: {
                    Text("월세")
                }

                Section {
                    MoneyField(title: "주택청약 납입액", value: $model.profile.subscriptionSavings, help: "무주택 세대주이고 총급여 7천만원 이하면 연 300만원 한도로 40%를 소득공제받아요. 가입 은행에 무주택확인서를 제출해야 해요.", chips: [100_000, 250_000])
                    MoneyField(title: "전세대출 원리금 상환액", value: $model.profile.leaseLoanRepayment, help: "무주택 세대주가 국민주택규모 주택 전세자금 대출 원리금을 갚은 금액의 40%를 공제해요. 청약저축과 합쳐 연 400만원 한도예요.")
                } header: {
                    Text("청약·전세대출")
                }
            }

            Section {
                MoneyField(title: "주택담보대출 이자", value: $model.profile.mortgageInterest, help: "취득 당시 기준시가 6억원 이하 주택(1주택)의 장기주택저당차입금 이자상환액이에요. 상환 기간과 금리 방식에 따라 한도가 600만~2,000만원으로 달라져요.")
                if model.profile.mortgageInterest > 0 {
                    Picker("대출 조건", selection: $model.profile.mortgageType) {
                        ForEach(MortgageType.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.navigationLink)
                }
            } header: {
                Text("내 집 대출")
            }
        }
    }
}

struct PensionForm: View {
    @Environment(AppViewModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let rate = model.profile.salary <= model.rules.pension.salaryBoundary ? model.rules.pension.lowSalaryRate : model.rules.pension.highSalaryRate
        Form {
            Section {
                MoneyField(title: "연금저축", value: $model.profile.pensionSavings, chips: [1_000_000])
                MoneyField(title: "IRP (퇴직연금 개인납입)", value: $model.profile.irp, chips: [1_000_000])
            } header: {
                Text("연금계좌")
            } footer: {
                Text("납입액의 \(Money.percent(rate * 1.1))를 돌려받아요(지방세 포함, 총급여 5,500만원 기준). 연금저축 600만원, IRP 합산 900만원까지. 12월 31일 납입분까지 올해 공제돼요.")
            }

            Section {
                MoneyField(title: "국민성장펀드 투자액", value: $model.profile.growthFundInvestment, help: "2026년 신설된 국민참여형 국민성장집합투자증권저축이에요. 3천만원 이하 40%, 5천만원 이하 20%, 7천만원 이하 10%를 소득공제(최대 1,800만원)해요.\n\n주의: 3년 안에 환매하면 환매액의 14%를 추징하고, 펀드 만기까지 자금이 묶일 수 있어요. 직전 3년 중 금융소득종합과세 대상이었다면 가입할 수 없어요.")
            } header: {
                Text("투자")
            } footer: {
                Text("소득공제 종합한도(2,500만원)에 카드·청약·주택자금 공제와 합산돼요.")
            }
        }
    }
}

struct InsuranceMedicalForm: View {
    @Environment(AppViewModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                MoneyField(title: "국민연금", value: $model.profile.nationalPension)
                MoneyField(title: "건강·장기요양보험", value: $model.profile.healthInsurance)
                MoneyField(title: "고용보험", value: $model.profile.employmentInsurance)
                Button {
                    model.applySocialInsuranceEstimate()
                } label: {
                    Label("총급여로 자동 계산", systemImage: "wand.and.stars")
                }
                .disabled(model.profile.salary == 0)
            } header: {
                Text("4대보험 (본인 부담분)")
            } footer: {
                Text("급여명세서에서 떼어 간 금액 그대로 전액 소득공제돼요. 자동 계산은 2026년 요율(국민연금 4.75%, 건강 3.595%, 장기요양 0.4724%, 고용 0.9%) 기준 추정치예요.")
            }

            Section {
                MoneyField(title: "보장성보험료", value: $model.profile.insurancePremium, help: "실손·암·자동차보험 등 본인·기본공제 가족 명의(계약자 본인) 보험료. 연 100만원 한도 12% 세액공제.")
                MoneyField(title: "장애인전용 보험료", value: $model.profile.disabledInsurancePremium)
            } header: {
                Text("보험")
            }

            Section {
                MoneyField(title: "본인·65세 이상·장애인·6세 이하", value: $model.profile.medicalSelfAndSpecial, help: "한도 없이 공제되는 의료비예요. 본인, 만 65세 이상, 장애인, 만 6세 이하 자녀, 중증·희귀난치 산정특례자 의료비를 넣어 주세요.")
                MoneyField(title: "그 밖의 가족", value: $model.profile.medicalGeneral, help: "배우자·자녀 등 나머지 가족의 의료비. 연 700만원 한도. 의료비는 나이·소득과 관계없이 생계를 같이 하는 가족 몫을 공제받을 수 있어요.")
                MoneyField(title: "난임시술비", value: $model.profile.medicalInfertility, help: "공제율 30%, 한도 없음.")
                MoneyField(title: "미숙아·선천성이상아", value: $model.profile.medicalPremature, help: "공제율 20%, 한도 없음.")
            } header: {
                Text("의료비")
            } footer: {
                Text("총급여의 3%(\(Money.short(Int(Double(model.profile.salary) * model.rules.medical.thresholdRate))))를 넘는 금액부터 15% 공제돼요. 안경·콘택트렌즈(1인 50만원), 산후조리원(출산 1회 200만원), 보청기도 포함. 실손보험으로 돌려받은 금액은 빼고 넣어 주세요.")
            }
        }
    }
}

struct EducationForm: View {
    @Environment(AppViewModel.self) private var model
    @State private var editingChild: ChildInfo?

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                MoneyField(title: "본인 교육비", value: $model.profile.selfEducation, help: "대학원·대학 등록금, 직업능력개발훈련 수강료, 학자금대출 원리금 상환액 등. 한도 없이 15% 세액공제. 2026년부터 평생교육시설 학위과정·직업훈련 수강료는 카드가 아닌 교육비로 공제돼요.")
            } header: {
                Text("나")
            }

            Section {
                if model.profile.children.isEmpty {
                    Text("가족 화면에서 자녀를 추가하면 여기에서 교육비를 넣을 수 있어요.")
                        .foregroundStyle(.secondary)
                }
                ForEach(model.profile.children) { child in
                    Button {
                        editingChild = child
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(child.name.isEmpty ? "\(String(child.birthYear))년생 자녀" : child.name)
                                Text(child.schoolLevel.title).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(child.educationExpense > 0 ? Money.short(child.educationExpense) : "입력")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(.primary)
                }
            } header: {
                Text("자녀")
            } footer: {
                Text("취학 전·초중고 1명당 300만원, 대학생 900만원 한도로 15% 세액공제. 초2 이하 예체능 학원비도 올해부터 포함돼요.")
            }
        }
        .sheet(item: $editingChild) { child in
            ChildEditor(child: child, taxYear: model.taxYear) { updated in
                if let index = model.profile.children.firstIndex(where: { $0.id == updated.id }) {
                    model.profile.children[index] = updated
                }
            }
        }
    }
}

struct DonationForm: View {
    @Environment(AppViewModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                MoneyField(title: "고향사랑기부금", value: $model.profile.hometownDonation, chips: [100_000])
            } header: {
                Text("고향사랑기부")
            } footer: {
                Text("10만원까지 전액, 10만~20만원은 40%(2026년 상향), 그 이상은 15% 세액공제. 기부액의 30%를 답례품으로 받아요. 연 2,000만원 한도.")
            }
            Section {
                MoneyField(title: "정치자금기부금", value: $model.profile.politicalDonation)
            } footer: {
                Text("10만원까지 전액, 초과분 15% 세액공제.")
            }
            Section {
                MoneyField(title: "일반·종교단체 기부금", value: $model.profile.generalDonation, help: "사회복지단체, 종교단체, 국가·지자체(특례) 기부금을 합쳐 넣어 주세요. 1천만원까지 15%, 초과분 30%. 기부금 영수증이 간소화 자료에 없으면 단체에서 받아 회사에 내야 해요.")
            } footer: {
                Text("기본공제 대상 가족(나이 제한 없음) 명의 기부금도 합산할 수 있어요.")
            }
        }
    }
}
