---
name: email-outbox
description: outbox 테이블에 쌓인 메일 발송·R2 삭제 작업을 Edge Function으로 처리할 때 사용. 재시도·반송·템플릿·다국어 포함.
---
# outbox 작업자

## 구조
DB 함수는 외부로 직접 메일을 보내지 않고 `outbox(kind, user_id, payload)`에 기록만 한다. Edge Function `outbox-worker`가 5분마다 미처리 건을 가져와 처리 후 `done_at` 기록. → 트랜잭션 안에서 외부 호출을 하지 않아 실패해도 DB 상태가 꼬이지 않는다.

## 처리 순서
```ts
const { data: jobs } = await admin.from('outbox').select('*').is('done_at', null).order('id').limit(100);
for (const j of jobs) {
  try {
    if (j.kind.startsWith('email_')) await sendEmail(j);          // SES 또는 Resend
    if (j.kind === 'r2_delete_prefix') await deletePrefix(j.payload.prefix);
    await admin.from('outbox').update({ done_at: new Date().toISOString() }).eq('id', j.id);
  } catch (e) { /* attempts 컬럼 +1, 3회 실패 시 alert */ }
}
```
- 삭제된 사용자의 이메일 주소는 profiles에 없으므로, 삭제 예고 시점에 **발송용 주소를 payload에 넣지 말고** 예고·최종 메일은 삭제 전에 처리한다(순서 보장: outbox id 순).
- 이메일 주소 출처: auth.users.email(관리 API) 또는 온보딩에서 받은 안내용 이메일.

## 메일 서비스
- Amazon SES: 기본 $0.10/1,000통(2026-07 요금제 도입, 계정 플랜 확인) — 도메인 인증(SPF·DKIM·DMARC) 필수, 샌드박스 해제 신청
- 대안: Resend 등 무료 구간이 있는 서비스(현재 요금은 공식 페이지 확인)
- 발신: `no-reply@<도메인>`, 회신 주소는 지원 메일

## 템플릿
`emails/{kind}.{locale}.html` + 텍스트 버전. 변수: nickname, last_seen, delete_after, login_url. 다국어는 profile.locale.

## R2 접두사 삭제
ListObjectsV2(prefix) → DeleteObjects(최대 1,000개씩). 삭제 후 다시 list 해서 0개 확인.

## 테스트
SES 메일박스 시뮬레이터 주소(success/bounce)로 발송 → 반송 처리 경로 확인. 동일 job 두 번 실행 → 메일 1통.
