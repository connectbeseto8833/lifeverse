---
name: project-bootstrap
description: 빈 폴더에서 LIFEVERSE 앱 저장소를 처음 만들 때 사용. Vite+React+TS PWA, 폴더 구조, i18n, 린트·테스트, 환경변수 템플릿을 한 번에 세팅한다.
---
# 프로젝트 골격 만들기

## 결과물
```
app/                 # PWA (React + Vite + TS)
  src/
    routes/          # 화면 (PRD §6 번호 순)
    features/        # diary, editor, memory, museum, shop, settings
    lib/supabase.ts  # anon 키만 사용
    i18n/ko.json en.json
  public/manifest.webmanifest
supabase/
  migrations/        # 0001_init.sql = project/schema.sql 복사본
  functions/         # Edge Functions (Deno)
  seed.sql           # 합성 데이터만
tests/e2e/           # Playwright
reports/             # 에이전트 작업 보고서
.env.example         # 이름만, 값 없음
```

## 절차
1. `npm create vite@latest app -- --template react-ts`
2. 의존성: `@supabase/supabase-js @tanstack/react-query zustand react-router-dom i18next react-i18next`
3. 개발: `vitest @playwright/test eslint prettier`
4. PWA: `vite-plugin-pwa` (registerType: 'autoUpdate', 오프라인 셸 캐시. API 응답은 캐시하지 않음)
5. `.env.example`: `VITE_SUPABASE_URL=`, `VITE_SUPABASE_ANON_KEY=`, `VITE_R2_PUBLIC_BASE=` — service_role·R2 비밀키는 절대 VITE_ 접두사 금지(번들에 포함됨)
6. i18n: 기본 ko, 대체 en. 날짜는 `Intl.DateTimeFormat`, 숫자는 `Intl.NumberFormat`.
7. `package.json` scripts: `dev`, `build`, `test`, `e2e`, `typecheck`.

## 수용 기준
- `npm run build` 성공, `npm test` 0 실패
- 번들(dist/)에서 `service_role` 문자열 검색 결과 0
- Lighthouse PWA 설치 가능 표시

## 흔한 실수
- Supabase 키를 코드에 직접 붙여넣기 → 항상 env
- 처음부터 3D 라이브러리 설치 → 2단계 전까지 설치하지 않는다(번들 크기)
