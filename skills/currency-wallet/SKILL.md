---
name: currency-wallet
description: 화폐 3종(동전·지폐·수표/쿠폰) 지갑·잔액·원장·동전 지급·아이템 구매·쿠폰 사용·지폐 충전/청약철회를 구현하거나 검수할 때 사용. 코인, L$, 포인트, 쿠폰 관련 작업 전부.
---
# 화폐 3종 지갑

## 규칙 (PRD §5.7, DECISIONS D-18~D-20)
| | 동전 coin | 지폐 bill (L$) | 수표 voucher |
|---|---|---|---|
| 생기는 곳 | 활동 보상(`coin_rules`) | 결제 확인 후 `credit_bills` | 운영자 발행 코드 → `redeem_voucher` |
| 사라지는 곳 | `buy_item(..., 'coin')` | `buy_item(..., 'bill')`, 입장권 | 사용 즉시 혜택으로 바뀜 |
| 전환 | 없음 | 없음 | 정해진 혜택(coin / item / plus_days)만 |
| 만료 | 없음 | **없음** (애플 3.1.1) | expires_at |

세 화폐를 하나로 합친 "포인트" 필드를 만들지 않는다. 화폐 종류는 항상 enum `currency`로 구분.

## DB 구조 (schema.sql 구현 완료)
- `wallets(user_id, currency, balance ≥ 0)` — 표시용 잔액
- `wallet_ledger(…, delta, reason, idempotency_key UNIQUE)` — 모든 변동의 원본. 잔액은 이 합과 같아야 함
- `bill_lots(purchase_id UNIQUE, amount, remaining)` — 지폐 충전 묶음. 사용은 먼저 충전한 것부터
- `coin_rules(reason, amount, daily_cap)` — 동전 보상표(데이터로 조정)
- `vouchers`, `voucher_redemptions(voucher_id, user_id PK)` — 1인 1회

## 함수
| 함수 | 호출자 | 하는 일 | 주요 오류 |
|---|---|---|---|
| `claim_page_coins(page_id)` | 앱 | 유효 페이지면 동전 10, 같은 페이지·같은 내용 1회, 하루 50 | PAGE_NOT_VALID |
| `buy_item(item_id, 'coin'|'bill')` | 앱 | 잔액 차감 + 보유권 지급(한 트랜잭션) | NOT_SOLD_FOR_COIN/BILL, INSUFFICIENT_BALANCE, ALREADY_OWNED |
| `redeem_voucher(code)` | 앱 | 수표 혜택 지급 | VOUCHER_EXPIRED, VOUCHER_ALREADY_USED, VOUCHER_SOLD_OUT |
| `credit_bills(purchase_id, amount)` | 결제 서버만 | 지폐 충전(멱등) | PURCHASE_NOT_PAID |
| `refund_bills(purchase_id)` | 결제 서버만 | 7일 이내·미사용 묶음 환불 | REFUND_WINDOW_PASSED, BILLS_ALREADY_USED |
| `_ledger`, `_earn_coins` | 내부 | 원장 기록·상한 계산 | — |

다른 보상(질문 응답·스탬프·추억 자료 승인)은 같은 패턴으로 `_earn_coins(uid, 'earn_prompt', <prompt_id>)` 등을 부르는 security definer 함수를 추가한다. 멱등 키 = `reason:ref`.

## 화면
- 상단 지갑: 🪙 동전 / 💵 지폐 / 🎫 수표 3칸 따로. 합계 표시 금지.
- 아이템 카드: 판매하는 화폐만 버튼 표시("🪙 40" / "💵 20").
- 지폐 충전 화면: 묶음 가격, "7일 이내 사용하지 않은 묶음은 청약철회 가능", "충전한 지폐는 만료되지 않음", 만 18세 미만 차단.
- 동전 내역: 최근 원장 30건(이유·날짜·증감) — `wallet_ledger` RLS로 본인 것만.
- 동전 상한 도달 시: "오늘 받을 수 있는 동전을 다 받았어요. 기록은 계속 저장돼요." (기록을 막지 않는다)

## 악용 방지
- 동전은 사용자 간 이동 없음 → 다중 계정 농사의 이득이 없음.
- 페이지 보상은 content_hash 기준이라 같은 내용 복제·삭제 후 재작성으로 다시 받을 수 없음.
- 하루 상한은 한국 시간 자정 기준.
- 원장 합계 ≠ wallets 잔액이면 경보(매일 점검 쿼리):
```sql
select w.user_id, w.currency, w.balance, coalesce(sum(l.delta),0) as ledger
from wallets w left join wallet_ledger l using (user_id, currency)
group by 1,2,3 having w.balance <> coalesce(sum(l.delta),0);
```

## 테스트 (schema_test.sql T23~T31)
첫 완공 300동전 1회, 페이지 보상 상한 50·중복 0, 클라이언트 잔액 수정·원장 쓰기·충전 함수 호출 불가, 동전 구매·지폐 전용 차단·잔액 부족 롤백, 수표 1회·만료 거부, 같은 결제 중복 충전 방지, 사용한 묶음 환불 불가·미사용 묶음 환불.

## 법률 (D-20 ⛔)
실제 지폐 판매 전: 「전자금융거래법」 선불전자지급수단 해당 여부(2024 개정으로 업종 기준 삭제), 전자상거래법 청약철회 고지 위치, 서비스 종료 시 미사용 지폐 환불 절차를 privacy-legal-checklist 방식으로 조사하고 전문가 확인.
