---
name: floors-visibility-reservations
description: 층 증축(PLUS), 박물관·층·페이지 공개 범위, 초대, 정원·시간대 예약권, 입장권 단계 확장을 구현할 때 사용.
---
# 층·공개 범위·예약

## 공개 범위 계산 (서버 함수 can_view_floor 기준)
유효 범위 = min(박물관, 층). 소유자는 항상 가능. 소유자가 휴면 이상이면 타인은 불가.
- public: 누구나(익명 포함)
- link: 링크 토큰 보유자 (3단계: floors에 share_token 추가 예정)
- invite: access_grants에 유효한 권한
- private: 소유자만

페이지는 별도로 private면 벽에 걸려 있어도 소유자만 본다. "전시 = 자동 공개"가 아님을 화면에 표시:
"이 페이지는 비공개라 방문자에게는 빈 액자로 보여요."
→ 방문자 화면은 빈 슬롯을 아예 그리지 않는다(존재 노출 금지). 소유자 화면에만 회색 표시.

## 증축
- 2층 이상은 PLUS만(DB 트리거 `PLUS_REQUIRED_FOR_FLOORS`). PLUS 만료 시 기존 층은 읽기 전용 + 비공개로 전환(삭제하지 않음) — 만료 처리 작업에서 `update floors set visibility='private' where floor_index>1`.
- 층 용도: works(작품관), major(전공관), special(특별전), fan(팬 교류관).

## 초대
- 초대 링크 = 서명된 1회용 코드 → 수락 시 access_grants 생성(만료일 선택).
- 철회: revoked_at 설정 → 다음 요청부터 차단(캐시된 서명 이미지 URL은 최대 5분 유효 — 처리방침에 명시).

## 정원·예약 (무료 예약권)
- floors.capacity = 시간대(30분)당 정원. reservations(floor_id, visitor_id, slot_start) 삽입 시 트리거가 정원 확인(`SLOT_FULL`).
- 입장 시: 현재 시각이 예약 슬롯 안인지 확인. 정원 없는 층은 예약 불필요.
- 동시 접속 정원은 realtime presence 수로 표시만 하고, 강제는 예약 슬롯으로.

## 입장권 단계
1. (3단계) 무료 예약권 — 위 구조
2. (3~4단계) 화폐 티켓 — 소유자가 동전 또는 지폐 가격 설정. `tickets(floor_id, holder_id, valid_from, valid_to, refund_state)` + wallet_ledger(reason='spend_ticket'). 티켓은 지정 층만 열고 비공개 층을 열지 못함. 창작자 수익은 동전으로만 지급(currency-wallet).
3. 현금 판매·정산 — 법률·세무·스토어 정책 검토 후(DECISIONS D-11). 그 전까지 코드 경로 자체를 만들지 않는다.

## 테스트
schema_test.sql T10, T12, T15~T17, T19 + E2E: 초대 수락 → 열람 → 철회 → 차단.
