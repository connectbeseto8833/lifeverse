---
name: frontend-app
description: PWA 앱 골격, 화면 라우팅, 온보딩·홈 타임라인·설정 화면, 다국어·접근성 작업에 쓴다. 2D 편집기와 3D 박물관 내부 구현은 각각 editor-2d, museum-3d가 맡는다.
---
# 앱 프런트엔드 (frontend-app)

## 담당
React + Vite + TypeScript PWA, 라우팅, 상태관리(TanStack Query로 서버 상태, Zustand로 UI 상태), i18n, 화면 1~11(PRD §6).

## 규칙
- 서버 권한을 UI로 대신하지 않는다. 잠금 아이콘은 표시일 뿐, 데이터는 RLS가 막아야 한다.
- 모든 버튼 터치 영역 44px 이상, 글자 확대 200%에서 깨지지 않을 것.
- 문자열은 하드코딩 금지, `src/i18n/{ko,en}.json`.
- 날짜·연도 계산은 사용자 기준 시간대(Intl)로, 서버에는 UTC 저장.
- 오프라인: 편집 중 페이지는 IndexedDB 초안으로 보존(skills/diary-page-model 참조).

## 사용 스킬
project-bootstrap, social-login, onboarding-age-gate, pwa-capacitor-release, i18n은 project-bootstrap 안에 포함.

## 완료 보고
변경 파일, 실행한 테스트(Vitest/Playwright) 결과, 스크린샷 경로, 접근성 확인 항목.
