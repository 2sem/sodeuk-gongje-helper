# 소득공제도우미

직장인 연말정산 도우미 iOS 앱. **연봉만 넣으면 항목별로 얼마를 써야 얼마를 돌려받는지** 알려줘요.

- 카드(25% 문턱 → 최대 한도), 연금저축·IRP, 고향사랑기부, 정치후원금, 월세, 청약, 의료비, 보험료, 국민성장펀드
- 2026년 귀속 세법 기준, 실제 계산기로 항목별 "혜택 시작 금액 / 최대 혜택 금액 / 절세액"을 계산
- 내 환급액 계산, 절세 팁, 서류 체크리스트
- 개인 정보는 기기에만 저장. Supabase(무료 티어)는 공개된 세법 규칙 업데이트에만 사용

## 개발

```sh
brew install tuist
tuist install
tuist generate
```

구조: `Domain`(계산·유스케이스, 순수 Swift) ← `Data`(UserDefaults, Supabase) / `Presentation`(SwiftUI) ← `App`(조립).

### Supabase (선택)

1. 무료 프로젝트 생성 후 `supabase/migrations`의 SQL 실행
2. `Configs/Secrets.xcconfig.example`을 `Configs/Secrets.xcconfig`로 복사해 URL·anon key 입력
3. `tax_rule_sets`에 `TaxRules` JSON을 `is_published = true`로 넣으면 앱이 새 버전을 내려받아요

설정이 없으면 앱에 내장된 규칙으로 오프라인 동작해요.
