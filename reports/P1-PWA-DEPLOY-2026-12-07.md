# lifeverse PWA 셸 배포 · 2026-12-07

사용자 승인 후 기존 lifeverse Worker에만 검증한 정적 빌드를 Wrangler로 배포했다.
- URL: https://lifeverse.connect-beseto.workers.dev/
- Worker 버전: ce7f36b8-5c11-49d1-879d-ce1da6d67c78
- 빌드 원본: c7bfbb9. Git 트리거 커밋 70c6716은 소스 변경이 없다.
- Git 트리거는 lifemuseum 빌드를 시작했고 그 빌드는 실패했다. 최종 배포는 lifeverse를 명시한 직접 배포로 수행했다. Git 자동 배포는 검증되지 않았다.
- 실제 URL Chrome 검증 PASS: HTTP 200, 인생 다이어리 제목, CSP 및 nosniff, 웹 매니페스트, 서비스 워커 제어, 오프라인 새로고침.
- 운영 DB 마이그레이션, 결제, 유료 전환은 수행하지 않았다. 정적 셸 배포에 새로운 유료 서비스를 연결하지 않았다.
- 이번 검증은 정적 셸 범위다. 로그인, 다이어리 작성, MVP 전체 출시는 후속이다.
