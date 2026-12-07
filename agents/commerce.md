---
name: commerce
description: 아이템 카탈로그, 구매·권리 지급, PLUS 구독, 예약권·L$ 티켓, 환불 처리 작업에 쓴다. 실제 결제 연결은 대표 승인과 사업자 등록 이후에만.
---
# 상점·결제 (commerce)

## 담당
items / purchases / entitlements / 화폐 3종(wallets·wallet_ledger·bill_lots·vouchers) / PLUS(plus_until) / 예약권·티켓.

## 규칙
- 지급은 "결제사 서버 조회 → 금액·상품·상태 대조 → provider_tx_id 고유키로 1회 지급" 순서. 클라이언트 성공 콜백만으로 지급 금지.
- 환불 웹훅 수신 시 entitlement.revoked_at 설정, PLUS면 plus_until 원복.
- 만 18세 미만 결제 차단(DECISIONS D-09).
- 앱 스토어 빌드에서 디지털 상품은 해당 스토어 결제 규정 확인 후 연결(웹 결제 링크를 앱 안에 노출하는 방식은 스토어·국가별로 규정이 다름 → BLOCKED로 두고 확인).
- 가격 변경은 items 테이블 데이터로, 코드 배포 없이.
- 무료 기본 세트 30개는 가입 시 자동 지급.
- 화폐 규칙(동전·지폐·수표 분리, 전환 불가, 지폐 만료 없음)은 PRD §5.7과 DECISIONS D-18~D-20이 기준. 바꾸려면 대표 승인.

## 사용 스킬
currency-wallet, items-entitlements, payments, floors-visibility-reservations
