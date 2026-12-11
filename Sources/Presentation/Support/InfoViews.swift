import Domain
import SwiftUI

struct ChecklistView: View {
    @AppStorage("checklist.done") private var doneRaw = ""

    private let items: [(group: String, entries: [(String, String)])] = [
        ("1월 15일 간소화 서비스 개통 후", [
            ("간소화 자료 PDF 내려받기", "홈택스·손택스 → 연말정산 간소화 → 한 번에 내려받기"),
            ("부모님·성인 자녀 자료제공 동의", "가족이 먼저 동의해야 의료비·카드 자료가 조회돼요"),
        ]),
        ("간소화에 안 나오는 서류", [
            ("월세: 임대차계약서·이체 내역", "주민등록등본 주소와 계약서 주소가 같아야 해요"),
            ("안경·콘택트렌즈 영수증", "1인당 연 50만원, 시력교정용만"),
            ("교복·체육복 영수증", "중·고생 1인당 50만원"),
            ("종교단체·일부 기부금 영수증", "간소화에 없으면 단체에서 발급"),
            ("장애인증명서", "장애인 공제 첫 해 또는 변경 시"),
            ("가족관계증명서", "따로 사는 부모님, 주소가 다른 가족 공제 시"),
            ("혼인관계증명서", "결혼세액공제(2026년 혼인신고분까지)"),
            ("국민성장펀드 납입증명서", "가입 금융회사에서 발급"),
        ]),
        ("회사 제출", [
            ("소득·세액공제신고서 작성", "회사 시스템 또는 홈택스 편리한 연말정산"),
            ("2월 급여일 전 제출", "놓쳐도 5년 안에 경정청구로 돌려받을 수 있어요"),
        ]),
    ]

    var body: some View {
        let done = Set(doneRaw.split(separator: "|").map(String.init))
        List {
            ForEach(items, id: \.group) { group in
                Section(group.group) {
                    ForEach(group.entries, id: \.0) { entry in
                        Button {
                            var set = done
                            if set.contains(entry.0) { set.remove(entry.0) } else { set.insert(entry.0) }
                            doneRaw = set.sorted().joined(separator: "|")
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: done.contains(entry.0) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(done.contains(entry.0) ? Theme.saving : .secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.0).strikethrough(done.contains(entry.0))
                                    Text(entry.1).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                }
            }
        }
        .navigationTitle("서류 체크리스트")
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension TaxRulesSource {
    var label: String {
        switch self {
        case .bundled: "앱 내장"
        case .downloaded: "Supabase에서 받음"
        case .bundledFallback(let year): "앱 내장 (\(String(year))년 기준 추정)"
        }
    }
}

/// 올해 세법 규칙이 아직 없을 때 보여주는 안내.
struct RulesFallbackBanner: View {
    @Environment(AppViewModel.self) private var model

    var body: some View {
        if let year = model.rulesFallbackYear {
            Label("아직 \(String(model.taxYear))년 세법이 반영되지 않았어요. \(String(year))년 기준으로 추정한 금액이에요.", systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(Theme.payment)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.payment.opacity(0.1)))
        }
    }
}

/// 1~2월: 올해 지출은 끝났고 회사에 서류를 낼 때라는 안내.
struct SettlementCard: View {
    @Environment(AppViewModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("\(String(model.taxYear))년 지출은 끝났어요", systemImage: "tray.full.fill")
                .font(.headline)
            Text("지금은 회사에 서류를 낼 때예요. 아래 지출 가이드는 내년 계획용이에요.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if !model.profile.isEmpty {
                Text(model.result.refund >= 0
                     ? "입력한 대로면 예상 환급액 \(Money.won(model.result.refund))"
                     : "입력한 대로면 예상 추가 납부액 \(Money.won(-model.result.refund))")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(model.result.refund >= 0 ? Theme.saving : Theme.payment)
                    .monospacedDigit()
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: "1. 1월 15일부터 홈택스 간소화 자료 내려받기")
                Text(verbatim: "2. 간소화에 안 나오는 서류 챙기기 (월세·안경·교복 등)")
                Text(verbatim: "3. 회사 마감 전에 공제신고서 제출 (보통 1월 말~2월 초)")
            }
            .font(.subheadline)
            NavigationLink {
                ChecklistView()
            } label: {
                Text("서류 체크리스트 보기")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.cardBackground))
    }
}

struct AboutView: View {
    @Environment(AppViewModel.self) private var model
    @State private var confirmsReset = false

    var body: some View {
        List {
            Section("계산 기준") {
                LabeledContent("귀속연도", value: "\(String(model.rules.taxYear))년")
                LabeledContent("규칙 버전", value: "v\(model.rules.version)")
                LabeledContent("규칙 출처", value: model.rulesSource.label)
                if let checked = model.rulesLastChecked {
                    LabeledContent("마지막 확인", value: checked.formatted(date: .abbreviated, time: .shortened))
                }
                Text("소득세법(2025.12.23 법률 제21221호, 2026.4.21 법률 제21548호), 조세특례제한법 제126조의2·제91조의28, 국세청 2026년 귀속 연말정산 미리보기 안내를 바탕으로 해요. 세법이 바뀌면 앱 업데이트 없이 새 규칙을 내려받아요.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section("2026년 귀속 달라진 점") {
                Text("• 자녀 수에 따라 카드 공제 한도 최대 +100만원")
                Text("• 초2 이하 예체능 학원비 교육비 공제, 자녀 소득요건 폐지")
                Text("• 고향사랑기부 10만~20만원 구간 40%")
                Text("• 주말부부 각자 월세 공제, 3자녀 이상 100㎡ 주택")
                Text("• 자녀세액공제 만 9세 이상(2017년생 제외)")
                Text("• 국민성장펀드 소득공제 신설, 결혼세액공제는 올해가 마지막")
            }
            .font(.subheadline)
            Section("개인정보") {
                Text("입력한 급여·가족 정보는 이 기기에만 저장되고 서버로 전송되지 않아요. 서버에서는 공개된 세법 규칙만 내려받아요. 광고는 Google AdMob이 보여주며, 입력한 정보는 광고에 쓰이지 않아요.")
                    .font(.footnote)
                Button("입력한 정보 모두 지우기", role: .destructive) { confirmsReset = true }
            }
            Section {
                Text("이 앱은 참고용 계산기이며 세무 자문이 아니에요. 정확한 세액은 회사 연말정산 결과나 국세청(126)에서 확인하세요.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("계산 기준 · 개인정보")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("입력한 정보를 모두 지울까요?", isPresented: $confirmsReset, titleVisibility: .visible) {
            Button("지우기", role: .destructive) { model.reset() }
        }
    }
}
