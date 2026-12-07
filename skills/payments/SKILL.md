---
name: payments
description: PLUS 구독·아이템 구매의 결제 확인, 멱등 지급, 환불 회수를 구현할 때 사용. 웹 결제(PG)와 앱 스토어 결제 경로를 구분한다. 실제 결제는 대표 승인 전 샌드박스만.
---
# 결제

## 상태: 결제사 미정(DECISIONS D-15). 샌드박스·테스트 키로만 구현.

## 공통 흐름 (모든 결제사)
1. 클라이언트: 주문 생성 요청 → Edge Function `order-create`가 상품 id·가격을 **서버의 items/요금표**에서 읽어 주문(pending) 생성. 클라이언트가 보낸 가격은 무시.
2. 결제창 진행(결제사 SDK)
3. 완료 콜백/웹훅 → Edge Function `payment-confirm`이 **결제사 서버 API로 결제 건을 다시 조회**해 금액·통화·상태·주문 ID 대조
4. `insert into purchases ... on conflict (provider, provider_tx_id) do nothing` → 새로 들어간 경우에만 처리
   - 지폐 묶음: `select credit_bills(purchase_id, 지폐수량)` (service_role). 같은 결제로 두 번 불러도 1회만 충전(멱등, 테스트 T30)
   - PLUS: plus_until 연장
   - 아이템을 결제로 바로 파는 경로는 만들지 않는다(아이템은 화폐로만, currency-wallet 스킬)
5. 응답에 최종 상태 반환, 클라이언트는 보유 목록 새로고침

## PLUS 연장 규칙
`plus_until = greatest(plus_until, now()) + interval '1 month'` (연간은 1 year). 구독 갱신 웹훅도 같은 함수.

## 환불
- 지폐: `select refund_bills(purchase_id)` — 충전 7일 이내이고 그 묶음을 전혀 쓰지 않았을 때만 성공. 사용한 묶음은 `BILLS_ALREADY_USED`(T31). 스토어가 이미 환불해 버린 경우(사용자가 애플에 직접 요청 등)는 지폐 잔액을 음수로 만들 수 없으므로 잔액만큼 회수 + 부족분 기록 후 운영자 검토.
- PLUS: 해당 기간만큼 plus_until 차감, 휴면 규칙 재평가.

## 경로 구분
- 웹(PWA): 국내 PG(포트원·토스페이먼츠 등) 또는 Stripe. 사업자 등록·통신판매업 신고 필요 여부를 먼저 확인(BLOCKED 항목).
- iOS/Android 앱: 디지털 상품은 각 스토어 인앱 결제가 원칙. 외부 결제 안내 허용 범위는 국가·시점별로 다르므로 출시 직전 공식 문서로 재확인. 구현 후보: RevenueCat(구독 통합) 또는 Capacitor 인앱 결제 플러그인 + 서버 영수증 검증.
- Google Play는 연 매출 100만 달러까지 15% 수수료 구간이 있다(Play Console 서비스 수수료 문서 확인).

## 금지
- 클라이언트에서 entitlements/purchases 쓰기(RLS로 막혀 있음 — schema_test T11a, T14)
- 결제 키·웹훅 시크릿을 저장소에 커밋
- 미성년 결제
- 사용자 간 송금, L$ 현금 환전

## 테스트
같은 웹훅 2회 수신 → 지급 1회 / 금액 변조된 콜백 → 거부 / 환불 → 회수 / 네트워크 끊김 후 재시도 → 중복 없음
