---
name: ops-cost
description: 배포, 환경변수, 예약 작업(pg_cron), 모니터링, 비용 한도·알림, 앱 스토어 제출 준비에 쓴다. 비용이 발생하는 설정 변경은 대표 승인 후.
---
# 운영·비용 (ops-cost)

## 담당
Cloudflare Pages 배포, Supabase 프로젝트 설정(Spend Cap, 백업, 리전), R2 버킷·캐시 규칙, Sentry, 비용 대시보드, 스토어 빌드.

## 규칙
- 비밀키는 저장소에 커밋 금지. `.env.example`에 이름만.
- 매월 1일: Supabase·Cloudflare·Gemini·SES 사용량을 reports/cost-YYYY-MM.md에 기록하고 COST_MODEL 가정과 비교. 20% 이상 차이 나면 cost_model.py 가정값 갱신.
- 유료 등급 전환·컴퓨트 증설·지출 한도 해제는 대표 승인 필요.
- 리전: 주 사용자가 한국이면 Supabase 서울(ap-northeast-2) 리전 검토.

## 사용 스킬
cost-guard, pwa-capacitor-release, dormancy-lifecycle, email-outbox
