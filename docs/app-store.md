# App Store 제출 자료

## 기본 정보

- 이름: 소득공제도우미
- 부제: 연봉만 넣으면 보이는 연말정산 지출 가이드
- 카테고리: 금융
- 연령 등급: 4+
- 개인정보 처리방침 URL: https://sodeuk-gongje-helper.web.app/privacy (원문 `hosting/privacy.html`, `firebase deploy --only hosting`으로 배포)
- 마케팅 URL: https://sodeuk-gongje-helper.web.app (AdMob이 이 도메인의 `/app-ads.txt`를 확인해요. 원문 `hosting/app-ads.txt`)
- 앱 개인정보 (App Privacy): Google AdMob 때문에 "데이터 수집함"으로 답해요 (아래 표). 입력한 급여·가족 정보는 기기에만 있어요.
- 추적 (ATT): 예. 허용 여부는 첫 실행 후 묻고, `NSUserTrackingUsageDescription`에 이유를 적었어요.

| 데이터 유형 | 용도 | 사용자와 연결 | 추적 |
|---|---|---|---|
| 기기 ID (IDFA) | 제3자 광고 | 아니요 | 예 |
| 제품 상호작용 (광고 조회·클릭) | 제3자 광고, 분석 | 아니요 | 예 |
| 광고 데이터 | 제3자 광고 | 아니요 | 예 |
| 대략적 위치 (IP 기반) | 제3자 광고 | 아니요 | 예 |
| 충돌·성능 데이터 | 앱 기능, 분석 | 아니요 | 아니요 |

## 설명

연봉만 입력하면 2026년 귀속 연말정산에서 어디에 얼마를 써야 세금을 돌려받는지 알려드려요.

- 신용카드·체크카드: 공제가 시작되는 금액과 최대 혜택까지 남은 금액
- 연금저축·IRP, 의료비, 기부금, 월세: 항목별로 더 쓰면 돌려받는 금액
- 월별 카드 계획: 남은 달마다 신용카드·체크카드를 얼마씩 쓰면 되는지
- 부양가족: 부모님 공제를 누가 받으면 더 유리한지 비교
- 맞벌이 부부: 카드·의료비·자녀 공제를 누가 받으면 세금이 가장 적은지 추천
- 1~2월 연말정산 기간: 예상 환급액과 제출 체크리스트

입력한 정보는 기기에만 저장되고 서버로 보내지 않아요. 앱은 광고로 무료 운영돼요.

이 앱은 참고용 계산기이며 세무 자문이 아니에요. 정확한 세액은 회사 연말정산 결과나 국세청(126)에서 확인하세요.

## 키워드

연말정산,소득공제,세액공제,환급,13월의월급,카드공제,연금저축,IRP,월세공제,절세

## 버전

- 버전 1.0.0 (`MARKETING_VERSION`), 빌드 1 (`CURRENT_PROJECT_VERSION`), `Project.swift`에서 관리
- 빌드 번호는 배포할 때 TestFlight의 마지막 번호 + 1로 자동 지정돼요.

## 배포 (GitHub Actions + fastlane)

Actions → **DEPLOY IOS** → Run workflow. `심사제출`을 끄면 TestFlight에만 올리고, 켜면 App Store 심사까지 제출해요. 메타데이터와 스크린샷은 App Store Connect에서 직접 관리해요.

필요한 GitHub Secrets:

| 이름 | 내용 |
|---|---|
| `APPLE_TEAM_ID` | 개발자 팀 ID |
| `IOS_API_KEY` | App Store Connect API 키 JSON(`key_id`, `issuer_id`, `key`)을 base64로 인코딩한 값 |
| `IOS_CERT_P12_DATA` | Apple Distribution 인증서 `.p12`의 base64 |
| `IOS_CERT_P12_PWD` | `.p12` 비밀번호 |
| `IOS_KEYCHAIN` | CI에서 만들 임시 키체인 이름 (아무 값) |
| `IOS_KEYCHAIN_PWD` | 임시 키체인 비밀번호 (아무 값) |
| `IOS_PROFILE_DATA` | `com.2sem.taxgongjehelper`용 App Store 프로비저닝 프로파일의 base64 |

base64 만들기: `base64 -i 파일 | pbcopy`. 프로파일 이름은 프로파일 파일에서 자동으로 읽어요.

## 앱 아이콘

`Resources/App/Assets.xcassets/AppIcon.appiconset/AppIcon.png` (1024×1024, 알파 없음). `swift scripts/make-app-icon.swift <경로>`로 다시 만들 수 있어요.

## 스크린샷

`docs/app-store-screenshots/iphone-6.9/` (1320×2868, iPhone 17 Pro Max 시뮬레이터, 알파 없음). 6.9형만 올리면 다른 iPhone 크기는 App Store가 자동으로 줄여서 써요.

1. `1-main.png`: 연봉 입력 → 최대 환급 가능액과 항목별 가이드
2. `2-card-guide.png`: 신용·체크카드 공제 시작점·그래프·월별 계획
3. `3-couple-split.png`: 맞벌이 공제 나누기 추천
4. `4-refund.png`: 예상 환급액과 공제 항목
5. `5-onboarding.png`: 첫 화면

예시 프로필: 연봉 5,500만원, 기혼(배우자 연봉 3,800만원), 2018년생 자녀 1명, 카드 1,440만원, 연금저축 300만원.
