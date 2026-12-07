---
name: social-login
description: 구글·카카오·애플 로그인을 Supabase Auth로 연결할 때 사용. 콘솔 설정, 리디렉트 URL, 이메일 미제공 계정 처리, iOS 심사 4.8 대응 포함.
---
# 소셜 로그인 (Google · Kakao · Apple)

## 공통
- Supabase 대시보드 Authentication → Providers 에서 각 제공자 활성화.
- 콜백 URL: `https://<project>.supabase.co/auth/v1/callback` (로컬: `http://localhost:54321/auth/v1/callback`)
- 웹: `supabase.auth.signInWithOAuth({ provider, options: { redirectTo } })`
- 로그인 성공 직후 `rpc('touch_seen')` 호출(휴면 해제·마지막 접속 갱신).
- profiles 행이 없으면 온보딩 화면으로.

## Google
Google Cloud Console → OAuth 클라이언트(웹) 생성 → 승인된 리디렉트 URI에 Supabase 콜백 등록 → Client ID/Secret을 Supabase에 입력. OAuth 동의 화면 앱 이름·개인정보처리방침 URL 필요.

## Kakao
Kakao Developers 앱 생성 → 카카오 로그인 활성화 → Redirect URI에 Supabase 콜백 → 보안 탭에서 Client Secret 생성·활성화 → REST API 키와 Secret을 Supabase에 입력.
- `account_email` 동의 항목은 비즈 앱이어야 받을 수 있다. 개인 개발 단계에서는 Supabase Kakao 설정의 **Allow users without an email**을 켠다. (출처: https://supabase.com/docs/guides/auth/social-login/auth-kakao)
- 이메일이 없으면 휴면 안내 메일을 못 보낸다 → 온보딩에서 "안내 받을 이메일(선택)" 입력 + 앱 내 배너로 대체. 처리방침에 명시.

## Apple
- iOS 앱에서 구글·카카오 등 제3자 로그인을 쓰면 App Store 심사지침 4.8에 따라 개인정보 보호 기능(이름·이메일만 수집, 이메일 숨김 허용 등)을 갖춘 동등한 로그인 옵션이 필요하다. Sign in with Apple이 이를 충족한다. (출처: https://developer.apple.com/app-store/review/guidelines/#login-services)
- 웹: Services ID + 키(.p8)로 OAuth. 네이티브(Capacitor): Apple 로그인 플러그인으로 id_token을 받아 `signInWithIdToken({ provider: 'apple', token })`.
- Apple은 이메일 가리기(relay 주소)를 줄 수 있다 → 메일 발송 시 Apple 비공개 릴레이 도메인 등록 필요(Apple Developer의 이메일 소스 등록).

## 계정 연결 충돌
같은 이메일로 다른 제공자 로그인 시 Supabase는 이메일 확인 여부에 따라 자동 연결할 수 있다. 자동 연결 정책을 문서화하고, 설정 화면에 "연결된 로그인 수단" 표시 + 마지막 수단 해제 금지.

## 테스트
- 각 제공자로 신규 가입 → 온보딩 → 로그아웃 → 재로그인 시 같은 profile id
- 카카오 이메일 미동의 계정 가입 성공
- 탈퇴 후 같은 계정 재가입 시 새 profile (이전 데이터 없음)
