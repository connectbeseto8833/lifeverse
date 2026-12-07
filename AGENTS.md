# LIFEVERSE 개발 헌장 v0.3

모든 코딩 에이전트는 작업 전에 이 파일을 읽는다. Claude Code는 CLAUDE.md를 통해 이 파일을 읽는다.

## 1. 기준 문서 우선순위
1. `project/PRD_v03.md` — 제품 명세 (유일한 기준)
2. `project/DECISIONS.md` — 확정/기본값/보류 결정
3. `project/schema.sql` — 데이터·권한의 실제 정의 (테스트: `project/tests/schema_test.sql`)
4. `project/COST_MODEL.md` — 비용 가정
5. `project/LIFEVERSE_Masterplan_v02.docx` — 배경 자료. 위 문서와 충돌하면 무시

## 2. 절대 규칙
- 기본 비공개. 권한은 화면이 아니라 DB(RLS·함수)가 판단한다.
- 실제 개인정보 대신 합성 데이터. 실제 사용자 글을 무료 AI 등급에 보내지 않는다.
- 비밀키(service_role, R2, Gemini, 결제)는 저장소·클라이언트 번들에 넣지 않는다.
- 다음은 대표(시아) 승인 전 금지: 유료 플랜 전환, 결제 실연결, 운영 배포, 운영 DB 마이그레이션, 실제 메일 발송, 데이터 삭제.
- DECISIONS의 ⛔ 항목은 구현하지 않는다. 🟡 항목은 기본값으로 하되 바꾸기 쉽게.
- 모르는 법률·정책·가격은 단정하지 않는다. 공식 출처 URL과 확인일을 적거나 BLOCKED.
- 실행하지 않은 테스트는 NOT RUN. 실패를 성공으로 적지 않는다.

## 3. 작업 방식
- 한 번에 1개 작업, 역할 최대 3개(구현 1 + 검수 1 + 필요시 기획 1).
- 순서: 계획(lead-planner) → 데이터(backend-db) → 화면 → 독립 검수(qa-reviewer, security-privacy).
- 작성자와 검수자는 다른 대화(세션)에서 실행한다.
- 필요한 스킬만 연다: `python route.py <키워드>` 로 찾고 SKILL.md 1~3개만 읽는다.
- 결과 보고는 `reports/<작업ID>-<날짜>.md`: 변경 파일, 실행한 테스트와 결과, 비용 영향, 남은 위험, 다음 작업.
- 커밋은 작게, 메시지에 작업 ID.

## 4. 현재 단계
단계 1(다이어리 MVP). 3D·결제·실시간 행사 코드는 아직 작성하지 않는다(설계 문서 작성은 가능).

## 5. 역할 (agents/)
lead-planner · frontend-app · editor-2d · museum-3d · backend-db · security-privacy · content-memory · commerce · qa-reviewer · ops-cost
