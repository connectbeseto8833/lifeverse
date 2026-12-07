---
name: dormancy-lifecycle
description: 9개월 휴면·12개월 삭제 예고·30일 후 삭제·유료 사용자 보호·로그인 시 복귀를 예약 작업으로 운영할 때 사용. 법적 근거와 고지 문구 포함.
---
# 휴면·삭제 수명주기

## 법적 배경 (한국)
2023-09-15 시행 개인정보 보호법 개정으로 "1년 미이용 시 파기·분리보관" 의무(유효기간제)가 폐지됐다. 사업자는 서비스 특성에 맞게 휴면 정책을 자율로 정하되 **정보주체에게 사전 안내**해야 한다(개인정보위 안내, 보안뉴스 2023-12-01 보도). → 우리 정책(9개월 휴면, 12개월 예고, 30일 후 삭제)을 약관·개인정보처리방침·가입 화면에 명시한다.
해외 사용자(GDPR 등) 기준은 privacy-legal-checklist로 별도 확인.

## 일정 (DB 함수 run_lifecycle 구현 완료, schema_test T18~T21)
| 기준 시각 | 상태 | 처리 |
|---|---|---|
| 마지막 접속(또는 PLUS 만료 중 늦은 쪽) + 9개월 | dormant | 공개 중지, 안내 메일 |
| + 12개월 | deletion_notice | 삭제 예고 메일(삭제 예정일 표기) |
| 예고 + 23일 | (유지) | 최종 안내 메일 |
| 예고 + 30일 | 삭제 | auth.users 삭제(cascade), R2 삭제 작업 등록, 감사 기록만 남김 |
보호: PLUS 활성(plus_until > 기준 시각), archive_keep=true.

## 예약 실행 (Supabase pg_cron)
```sql
select cron.schedule('lifecycle-daily', '0 18 * * *',   -- UTC 18시 = 한국 03시
  $$ select public.run_lifecycle(now()) $$);
```
outbox 소비는 별도 Edge Function을 5분마다 호출(pg_cron + pg_net 또는 외부 스케줄러). email-outbox 스킬 참조.

## 복귀
앱 진입·로그인마다 `rpc('touch_seen')` → state=active, last_seen 갱신, reactivated 기록.

## 메일 문구 요지 (예고)
제목: "[LIFEVERSE] {닉네임}님의 인생 박물관이 {날짜}에 정리될 예정이에요"
본문: 마지막 접속일, 삭제 예정일, 삭제되는 것(페이지·사진·박물관), 남는 것(법정 보존 결제기록), 지금 할 수 있는 것(로그인하면 그대로 유지 / PDF·사진 내려받기 / PLUS로 보관), 수신 거부 불가 사유(서비스 필수 안내).

## 주의
- 이메일 없는 계정(카카오 미동의): 앱 배너만 가능 → 처리방침에 "이메일 미등록 시 앱 내 안내" 명시
- 반송 메일: outbox에 실패 기록, 재시도 2회 후 앱 배너
- 공동 행사 메시지: author_id null로 익명화(on delete set null)
- 백업: Supabase Pro 일 백업 7일 보관 → "삭제 후 최대 7일 백업에 남음" 고지
- R2 삭제 실패 재시도, 매월 고아 객체(DB에 없는 키) 정리 스크립트
