---
name: rls-policy-patterns
description: 권한·접근 제어(RLS) — 누가 무엇을 볼 수 있는지(소유자·공개·초대·전시·익명) 정책을 작성하거나 검수할 때 사용. 재귀 오류 회피법과 두 계정 테스트 방법 포함.
---
# RLS 정책 패턴

## 기본 원칙
- 기본 거부. 정책이 하나도 없으면 클라이언트는 아무것도 못 한다(= service_role 전용 테이블).
- 공개 범위 순위: private(0) < invite(1) < link(2) < public(3). 박물관과 층 중 **더 좁은 쪽**이 적용(`least(vis_rank(...))`).
- 소유자 상태가 active가 아니면(휴면 등) 타인에게 숨김.
- 비공개 대상은 "존재 여부"도 숨긴다: 목록 API는 RLS 결과만 반환하고 개수·이름을 따로 계산하지 않는다.

## 패턴
```sql
-- 소유자 전체
create policy x_owner on t for all using (owner_id = auth.uid()) with check (owner_id = auth.uid());
-- 공개 읽기 (소유자 활성 조건 포함)
create policy x_public on t for select using (
  visibility = 'public' and exists (select 1 from public_profiles pp where pp.id = owner_id));
-- 부모를 따라가는 자식 테이블: 부모 테이블 RLS를 그대로 재사용
create policy child_follow on child for select using (exists (select 1 from parent p where p.id = parent_id));
```

## 무한 재귀 피하기
A 정책이 B를 조회하고 B 정책이 A를 조회하면 `infinite recursion detected in policy`. 해결: 한쪽 확인을 `security definer` 함수로 감싼다(함수 안에서는 RLS를 다시 타지 않음).
```sql
create function owns_floor(f uuid) returns boolean language sql stable security definer
set search_path = public as $$ select exists(select 1 from floors f join museums m on m.id=f.museum_id
  where f.id = $1 and m.owner_id = auth.uid()) $$;
```
security definer 함수는 반드시 `auth.uid()` 기준으로 범위를 좁히고, 임의 uid를 받는 함수는 `revoke execute from public`.

## 사진(R2)은 RLS 밖
R2 객체는 DB 정책이 적용되지 않는다. 비공개 사진은 **짧은 만료(5분) 서명 GET URL**을 Edge Function이 RLS로 페이지 열람 권한을 확인한 뒤 발급. 공개 사진만 CDN 고정 URL.

## 두 계정 테스트 (필수)
로컬: `project/tests/schema_test.sql` 의 `set role authenticated; select set_config('request.jwt.claim.sub', '<uuid>', false);` 방식.
E2E: Playwright에서 브라우저 컨텍스트 2개로 A가 만든 리소스 ID를 B가 직접 요청 → 0건/403 확인.
