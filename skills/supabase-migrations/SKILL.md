---
name: supabase-migrations
description: 테이블·컬럼·함수·정책을 추가하거나 바꿀 때 사용. Supabase CLI로 마이그레이션 파일을 만들고 로컬에서 검증한 뒤 원격에 적용하는 절차.
---
# Supabase 마이그레이션

## 전제
- Supabase CLI 설치, 로컬 실행은 Docker 필요(`supabase start`).
- Docker가 없으면 `project/tests/schema_test.sql` 방식(일반 Postgres + auth 흉내)으로 검증 가능.

## 절차
1. `supabase migration new <짧은_이름>` → `supabase/migrations/<타임스탬프>_<이름>.sql`
2. 한 파일 = 한 목적. 테이블 생성과 RLS·정책·인덱스를 같은 파일에.
3. 파괴적 변경(컬럼 삭제·타입 변경)은 2단계: ① 새 컬럼 추가+이중 쓰기 ② 배포 확인 후 옛 컬럼 삭제.
4. `supabase db reset` 으로 처음부터 재적용 + seed. 실패하면 커밋 금지.
5. 테스트 추가: 새 정책마다 "허용 1건 + 거부 1건"을 schema_test.sql 또는 pgTAP에.
6. 원격 적용: `supabase link --project-ref <ref>` → `supabase db push` (대표 승인 후).
7. 타입 생성: `supabase gen types typescript --local > app/src/lib/database.types.ts`

## 체크리스트
- [ ] 새 테이블에 `enable row level security`
- [ ] security definer 함수에 `set search_path = public`
- [ ] 클라이언트가 바꾸면 안 되는 컬럼은 `revoke update` 후 허용 컬럼만 `grant update (...)`
- [ ] `revoke execute ... from public` 후 필요한 역할에만 grant (Postgres 기본값은 PUBLIC 실행 허용)
- [ ] 예약어(`by`, `order`, `user` 등)를 변수명으로 쓰지 않았는지

## 롤백
마이그레이션은 되돌리기 파일을 따로 작성(`..._down.sql`)하고 README 롤백 절차에 경로를 적는다. 운영 DB 롤백 전 백업 시점 확인(Pro는 일 단위 7일).
