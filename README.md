# 소득공제도우미

> 연봉만 넣으면 **"어디에 얼마를 써야 세금을 얼마나 돌려받는지"** 알려주는 직장인 연말정산 iOS 앱

<p align="center">
  <a href="https://youtube.com/shorts/f_kpMxEk4G0"><img src="docs/demo.gif" width="300" alt="소득공제도우미 데모 (YouTube에서 보기)"></a>
</p>

<p align="center">▶️ <a href="https://youtube.com/shorts/f_kpMxEk4G0"><b>데모 영상 보기 (YouTube Shorts, 한국어 내레이션)</b></a></p>

| 얼마 쓸까 (메인) | 가족·상황 (고급) | 누가 공제받을까? |
|---|---|---|
| <img src="docs/planner.png" width="240"> | <img src="docs/family.png" width="240"> | <img src="docs/claim-compare.png" width="240"> |

> 📅 **대상: 2026년 귀속 소득 → 2027년 1~2월 연말정산.** 12월 31일까지 쓴 돈만 반영되므로, 앱이 남은 일수(D-day)와 함께 지금 얼마를 더 쓰면 되는지 알려줘요.

## 왜 만들었나

연말정산 공제 규칙은 복잡해요. "신용카드는 총급여 25%를 넘겨야 한다", "연금저축은 900만원까지" 같은 규칙을 알아도, **내 연봉이면 얼마를 써야 얼마가 돌아오는지**는 계산하기 어려워요.
소득공제도우미는 연봉 하나만 넣으면 항목마다 이 숫자를 바로 보여줘요.

## 주요 기능

- **연봉별 지출 가이드 (메인)**: 항목마다 아래 세 숫자를 보여줘요.
  - 혜택 시작 금액
  - 혜택을 다 받는 금액
  - 돌려받는 세금
  - 대상 항목: 신용·체크카드, 대중교통, 연금저축·IRP, 고향사랑기부, 정치후원금, 월세, 주택청약, 의료비, 보장성 보험, 국민성장펀드
- **돌려받는 비율 순 정렬**: "100원 쓰면 몇 원 돌아오나" 순으로 보여줘요.
  - 생활비(카드), 저축(연금·청약), 기부를 구분해요.
- **남은 혜택**: 요약 카드에 "이미 채움 X / 남은 혜택 Y"와 "Z원 더 쓰면 Y원 더 돌려받아요"를 보여줘요. 입력한 금액에 맞춰 바로 바뀌어요.
- **그래프와 슬라이더**: "이만큼 쓰면 이만큼 돌아와요" 곡선을 보여줘요. 고른 금액은 내 정보로 바로 저장돼요.
- **가족·상황 (고급)**: 배우자, 자녀, 부모·조부모, 형제자매를 넣을 수 있어요.
  - 가족 한 명당 줄어드는 세금을 보여줘요.
  - 나이 요건이 안 맞으면 이유를 알려줘요.
  - 월세 여부와 무주택 세대주 여부를 반영해요.
- **누가 부모님 공제를 받을까?**: 형제자매나 배우자의 연봉을 넣으면 누가 받는 게 세금이 더 줄어드는지 비교해 추천해요.
- **내 환급액**: 항목별 입력으로 예상 환급액이나 추가 납부액을 계산해요.
  - 계산 내역, 절세 팁, 회사에 낼 서류 체크리스트도 있어요.
- **개인정보 보호**: 연봉과 가족 정보는 기기에만 저장돼요. 서버로 보내지 않아요.

## 기술 스택

- **iOS 17+, SwiftUI, Swift Charts**
- **Tuist**로 프로젝트 생성
- **Clean Architecture**

```
App ──▶ Presentation (SwiftUI, @Observable ViewModel)
   └──▶ Data (UserDefaults 저장소, Supabase 원격 세법 규칙)
              └──▶ Domain (순수 Swift: TaxRules, YearEndTaxCalculator, UseCases)
```

  - `Domain`: 세율·공제 규칙(`TaxRules.year2026`), 연말정산 계산기, 유스케이스
    - `EstimateSpendingPlanUseCase`: 항목별 문턱과 최대 혜택을 1만원 단위 이분 탐색으로 계산
    - `CompareDependentClaimUseCase`: 부모님 공제를 누가 받을지 비교
  - `Data`: 프로필 로컬 저장, 세법 규칙 원격 동기화와 캐시
  - 단위 테스트 56개 (`DomainTests`, `DataTests`)
- **Supabase (무료 티어)**: 세법 규칙 배포 서버로 써요.
  - 세법은 매년 바뀌어요. `tax_rule_sets` 테이블에 새 규칙 JSON을 올리면, 앱 업데이트 없이 모든 사용자의 계산 기준이 바뀌어요.
  - RLS로 공개된(`is_published`) 행만 anon으로 읽을 수 있어요.
  - 개인정보는 보내지 않아요.
  - 연결이 없으면 앱에 내장된 규칙으로 오프라인 동작해요.

## 실행 방법

```sh
brew install tuist
tuist install
tuist generate
# Xcode에서 TaxGongjeHelper 스킴 실행
```

테스트:

```sh
xcodebuild -workspace TaxGongjeHelper.xcworkspace -scheme TaxGongjeHelper \
  -destination "id=$(xcrun simctl list devices available | grep -m1 iPhone | grep -oE '[0-9A-F-]{36}')" test
```

### Supabase 연결

이 저장소는 실제 Supabase 무료 프로젝트(`dbfkqtrbjaahmktzyldh`)에 연결되어 있어요(`Configs/App.xcconfig`).
publishable key는 공개용 클라이언트 키예요. RLS로 공개된 행만 읽을 수 있어요.

- 테이블: `public.tax_rule_sets` 한 개 (`tax_year`, `version`, `rules jsonb`, `is_published`)
- 스키마: [`supabase/migrations/20261210000000_tax_rule_sets.sql`](supabase/migrations/20261210000000_tax_rule_sets.sql)
- 시드: [`supabase/seed.sql`](supabase/seed.sql). 2026년 규칙 v2를 공개해요.
- 동작:
  1. 앱이 실행되면 내장 규칙(v1)으로 바로 계산해요.
  2. Supabase에서 더 높은 버전(v2)을 받아 캐시하고 다시 계산해요.
  3. 받은 규칙은 **내 환급액 → 계산 기준과 개인정보** 화면에 `규칙 출처: Supabase에서 받음`으로 표시돼요.

#### 앱에서 Supabase를 쓰는 곳

| 단계 | 파일 | 하는 일 |
|---|---|---|
| 1. 설정 | [`Configs/App.xcconfig`](Configs/App.xcconfig) → [`Project.swift`](Project.swift) | URL과 publishable key를 Info.plist의 `SUPABASE_URL`, `SUPABASE_ANON_KEY`로 넣어요 |
| 2. 의존성 | [`Tuist/Package.swift`](Tuist/Package.swift) | `supabase-swift` SDK를 써요 |
| 3. 클라이언트 생성 | [`Sources/App/AppContainer.swift`](Sources/App/AppContainer.swift) | Info.plist 값으로 `SupabaseTaxRulesDataSource`를 만들어 `DefaultTaxRulesRepository`에 주입해요 |
| 4. 조회 | [`Sources/Data/Remote/TaxRulesRemoteDataSource.swift`](Sources/Data/Remote/TaxRulesRemoteDataSource.swift) | `tax_rule_sets`에서 `tax_year`가 맞고 `is_published = true`인 행 중 `version`이 가장 높은 것을 읽어요 |
| 5. 캐시와 폴백 | [`Sources/Data/Repositories/DefaultTaxRulesRepository.swift`](Sources/Data/Repositories/DefaultTaxRulesRepository.swift) | 내장 규칙보다 버전이 높을 때만 받아서 UserDefaults에 캐시해요. 실패하면 캐시나 내장 규칙을 써요 |
| 6. 호출 시점 | [`HomeView.swift`](Sources/Presentation/Home/HomeView.swift) `.task` → [`AppViewModel.refreshRules()`](Sources/Presentation/App/AppViewModel.swift) | 홈 화면이 뜰 때 한 번 받아요. 새 규칙이 오면 모든 계산을 다시 해요 |
| 7. 표시 | [`InfoViews.swift`](Sources/Presentation/Support/InfoViews.swift) | 계산 기준 화면에 규칙 버전과 출처를 보여줘요 |

Domain 계층은 `TaxRulesRepository` 프로토콜만 알아요. Supabase는 Data 계층 안에만 있어요.

직접 프로젝트를 쓰려면:
1. SQL Editor에서 마이그레이션과 `seed.sql`을 실행해요.
2. `Configs/Secrets.xcconfig.example`을 `Configs/Secrets.xcconfig`로 복사해 URL과 key를 넣어요.

## 주의

세법 수치는 2026년 귀속 기준으로 공개 자료를 조사해 반영한 **추정치**예요. 실제 신고는 국세청 홈택스 연말정산 미리보기와 회사 안내를 따르세요.
