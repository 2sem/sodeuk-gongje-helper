import Domain
import SwiftUI

struct EditScreen: View {
    let section: EditSection

    var body: some View {
        LiveResultContainer {
            Group {
                switch section {
                case .income: IncomeForm()
                case .family: FamilyForm()
                case .card: CardForm()
                case .housing: HousingForm()
                case .pension: PensionForm()
                case .insuranceMedical: InsuranceMedicalForm()
                case .education: EducationForm()
                case .donation: DonationForm()
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .navigationTitle(section.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct IncomeForm: View {
    @Environment(AppViewModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                MoneyField(
                    title: "총급여",
                    value: $model.profile.salary,
                    help: "올해 1월~12월에 받은 연봉·상여·수당의 합계에서 비과세 소득(식대 월 20만원, 보육수당 자녀 1명당 월 20만원 등)을 뺀 금액이에요.\n\n정확한 값은 홈택스 '연말정산 미리보기'나 회사 급여명세서에서 확인할 수 있어요. 12월 급여가 아직이면 예상치로 넣어도 괜찮아요.",
                    chips: [1_000_000, 10_000_000]
                )
            } footer: {
                Text("비과세 수당을 뺀 금액이에요. 모르면 연봉으로 넣어도 대략 맞아요.")
            }

            Section {
                Picker("계산 방법", selection: Binding(
                    get: { model.profile.effectivePrepaidTaxSource },
                    set: { model.profile.prepaidTaxSource = $0 }
                )) {
                    Text("연봉으로 추정").tag(PrepaidTaxSource.estimate)
                    Text("급여명세서로 입력").tag(PrepaidTaxSource.payslip)
                }
                .pickerStyle(.segmented)
                if model.profile.effectivePrepaidTaxSource == .estimate {
                    LabeledContent("추정한 소득세", value: Money.won(model.result.prepaidIncomeTax))
                        .monospacedDigit()
                } else {
                    MoneyField(
                        title: "이미 낸 소득세",
                        value: $model.profile.prepaidIncomeTax,
                        help: "회사가 매달 월급에서 미리 떼어 간 소득세(기납부세액) 합계예요. 지방소득세(소득세의 10%)는 빼고 넣어 주세요. 앱이 자동으로 더해서 계산해요."
                    )
                    MonthlyHelper(title: "급여명세서로 계산하기") { model.profile.prepaidIncomeTax = $0 }
                }
            } header: {
                Text("이미 낸 소득세 (기납부세액)")
            } footer: {
                if model.profile.effectivePrepaidTaxSource == .estimate {
                    Text("직장인은 회사가 매달 국세청 간이세액표대로 소득세를 떼어 가요. 총급여와 부양가족 수로 계산한 추정치라 실제와 다를 수 있어요. 급여명세서 금액을 넣으면 더 정확해요.")
                } else {
                    Text("급여명세서의 '소득세' 칸 × 일한 개월 수예요. 지방소득세는 빼고 넣어 주세요.")
                }
            }
        }
    }
}

struct FamilyForm: View {
    @Environment(AppViewModel.self) private var model
    @State private var editingChild: ChildInfo?
    @State private var editingDependent: DependentInfo?

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                Toggle("여성이에요", isOn: $model.profile.isWoman)
                Toggle("세대주예요", isOn: $model.profile.isHouseholdHead)
                Toggle("본인 장애인", isOn: $model.profile.isSelfDisabled)
            } header: {
                Text("나")
            } footer: {
                Text("여성 근로자는 조건에 따라 부녀자공제 50만원을 받을 수 있어요.")
            }

            Section {
                Toggle("배우자가 있어요", isOn: $model.profile.isMarried)
                if model.profile.isMarried {
                    Toggle("배우자 기본공제 받기", isOn: $model.profile.hasSpouseDeduction)
                    if model.profile.hasSpouseDeduction {
                        Toggle("배우자 장애인", isOn: $model.profile.isSpouseDisabled)
                    }
                } else {
                    Toggle("한부모예요", isOn: $model.profile.isSingleParent)
                }
                Toggle("\(String(model.taxYear))년에 혼인신고 했어요", isOn: $model.profile.marriedThisYear)
            } header: {
                Text("배우자·결혼")
            } footer: {
                Text("배우자 기본공제는 배우자 연 소득이 100만원 이하(근로소득만 있으면 총급여 500만원 이하)일 때만 받을 수 있어요. 결혼세액공제 50만원은 \(String(model.taxYear))년 12월 31일 혼인신고분까지예요.")
            }

            Section {
                ForEach(model.profile.children) { child in
                    Button {
                        editingChild = child
                    } label: {
                        HStack {
                            Text(child.name.isEmpty ? "자녀" : child.name)
                            Spacer()
                            Text("\(String(child.birthYear))년생 · 만 \(model.taxYear - child.birthYear)세")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(.primary)
                }
                .onDelete { model.profile.children.remove(atOffsets: $0) }
                Button {
                    editingChild = ChildInfo(birthYear: model.taxYear - 5, birthOrder: model.profile.children.count + 1)
                } label: {
                    Label("자녀 추가", systemImage: "plus.circle.fill")
                }
            } header: {
                Text("자녀 (만 20세 이하)")
            } footer: {
                Text("자녀세액공제는 \(String(model.taxYear))년 기준 만 \(model.rules.child.minAge)세 이상 자녀만 받아요(아동수당과 중복 방지). 대신 자녀 수만큼 카드 공제 한도가 최대 100만원 늘어나요.")
            }

            Section {
                ForEach(model.profile.dependents) { dependent in
                    Button {
                        editingDependent = dependent
                    } label: {
                        HStack {
                            Text(dependent.relation.title)
                            Spacer()
                            Text("만 \(dependent.age)세\(dependent.isDisabled ? " · 장애인" : "")")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(.primary)
                }
                .onDelete { model.profile.dependents.remove(atOffsets: $0) }
                Button {
                    editingDependent = DependentInfo(relation: .parent, age: 65)
                } label: {
                    Label("부모님·형제 추가", systemImage: "plus.circle.fill")
                }
            } header: {
                Text("그 밖의 부양가족")
            } footer: {
                Text("연 소득 100만원 이하인 만 60세 이상 부모님(따로 살아도 OK), 만 20세 이하 또는 60세 이상 형제자매가 대상이에요. 만 70세 이상이면 100만원 더 공제돼요. 형제끼리 중복 공제는 안 돼요.")
            }
        }
        .sheet(item: $editingChild) { child in
            ChildEditor(child: child, taxYear: model.taxYear) { updated in
                if let index = model.profile.children.firstIndex(where: { $0.id == updated.id }) {
                    model.profile.children[index] = updated
                } else {
                    model.profile.children.append(updated)
                }
            }
        }
        .sheet(item: $editingDependent) { dependent in
            DependentEditor(dependent: dependent) { updated in
                if let index = model.profile.dependents.firstIndex(where: { $0.id == updated.id }) {
                    model.profile.dependents[index] = updated
                } else {
                    model.profile.dependents.append(updated)
                }
            }
        }
    }
}

struct ChildEditor: View {
    @State var child: ChildInfo
    let taxYear: Int
    let onSave: (ChildInfo) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("이름 (선택)", text: $child.name)
                    Picker("출생연도", selection: $child.birthYear) {
                        ForEach((taxYear - 25...taxYear).reversed(), id: \.self) { year in
                            Text("\(String(year))년 (만 \(taxYear - year)세)").tag(year)
                        }
                    }
                    Toggle("장애인", isOn: $child.isDisabled)
                }
                if child.birthYear == taxYear || child.isAdoptedThisYear {
                    Section {
                        Stepper("\(child.birthOrder)째", value: $child.birthOrder, in: 1...10)
                    } header: {
                        Text("출산·입양 세액공제")
                    } footer: {
                        Text("올해 태어난(입양한) 아이는 첫째 30만원, 둘째 50만원, 셋째 이상 70만원을 공제받아요.")
                    }
                }
                Section {
                    Toggle("\(String(taxYear))년에 입양했어요", isOn: $child.isAdoptedThisYear)
                }
                Section {
                    Picker("과정", selection: $child.schoolLevel) {
                        ForEach(SchoolLevel.allCases, id: \.self) { level in
                            Text(level.title).tag(level)
                        }
                    }
                    if child.schoolLevel != .none {
                        MoneyField(title: "올해 낸 교육비", value: $child.educationExpense)
                    }
                } header: {
                    Text("교육비")
                } footer: {
                    Text("수업료·급식비·방과후·교복(1인 50만원)·체험학습(30만원)이 포함돼요. 2026년부터 만 9세 미만 또는 초2 이하 자녀의 예체능 학원·체육시설 수강료도 공제되고, 대학생 자녀에게 소득이 있어도 등록금 공제가 돼요. 한도: 취학 전·초중고 300만원, 대학생 900만원.")
                }
            }
            .navigationTitle(child.name.isEmpty ? "자녀" : child.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        onSave(child)
                        dismiss()
                    }
                }
            }
        }
    }
}

struct DependentEditor: View {
    @State var dependent: DependentInfo
    let onSave: (DependentInfo) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Picker("관계", selection: $dependent.relation) {
                    ForEach(DependentInfo.Relation.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Stepper("만 \(dependent.age)세", value: $dependent.age, in: 0...110)
                Toggle("장애인 (중증환자 포함)", isOn: $dependent.isDisabled)
            }
            .navigationTitle("부양가족")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        onSave(dependent)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
