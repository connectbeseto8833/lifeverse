---
name: pwa-capacitor-release
description: 웹(PWA) 배포, Capacitor로 iOS/Android 앱 포장, 스토어 제출 준비(계정·개인정보 라벨·심사 대응)를 할 때 사용.
---
# 배포와 스토어 출시

## 1. 웹(PWA) — 1단계부터
- Cloudflare Pages에 `app/` 빌드 연결(main 브랜치 자동 배포, PR 미리보기).
- 정적 자산 요청은 무료·무제한(Workers 요금 문서). API는 Supabase로 직접.
- `_headers`: 보안 헤더(CSP, X-Content-Type-Options, Referrer-Policy), 해시된 자산 장기 캐시.
- 서비스 워커는 앱 셸만 캐시, 사용자 데이터 응답은 캐시 금지(공용 기기 노출 방지).

## 2. 앱 포장 — 베타 이후
```
npm i @capacitor/core @capacitor/cli && npx cap init LIFEVERSE app.lifeverse
npm run build && npx cap add ios && npx cap add android && npx cap sync
```
- 필요한 네이티브 기능: 카메라/갤러리(@capacitor/camera), 공유, 푸시(선택), Apple 로그인 플러그인, 인앱 결제 플러그인
- 딥링크: OAuth 리디렉트용 커스텀 스킴/유니버설 링크 설정
- iOS 빌드에는 Mac + Xcode 필요(없으면 클라우드 빌드 서비스 검토, 비용 확인)

## 3. 스토어 계정과 비용
- Apple Developer Program 연 99 USD, Google Play 등록 25 USD 1회(COST_MODEL 출처).
- 개인 등록 시 판매자명이 본명으로 표시될 수 있음 → 사업자 등록 시점과 함께 결정.

## 4. 제출 체크리스트
- [ ] 로그인: Apple 로그인 포함(심사지침 4.8)
- [ ] 앱 안에서 계정 삭제 가능(Apple 요구사항: 계정을 만들 수 있으면 앱 내 삭제 제공 — 제출 시 최신 지침 재확인)
- [ ] 개인정보 라벨(App Privacy / Data safety): 수집 항목·목적·추적 여부
- [ ] 연령 등급 설문(사용자 생성 콘텐츠·채팅 있음 → 신고·차단 기능 필수)
- [ ] 디지털 상품 결제 경로(payments 스킬) 스토어 규정 확인
- [ ] 심사용 테스트 계정(합성 데이터로 100페이지 채운 계정 포함 — 박물관 기능 심사 가능하도록)
- [ ] 스크린샷·설명은 실제 구현 화면만

## 5. 업데이트
웹 코드 변경은 PWA 즉시 반영. 앱은 스토어 재심사 필요한 네이티브 변경과 구분해 기록.
