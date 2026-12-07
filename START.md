# 처음 실행 순서 (코딩 에이전트에 한 단계씩 붙여넣기)

준비: 이 폴더를 코딩 에이전트(Claude Code, Codex 등)에서 연다. Claude Code를 쓰면 아래 한 번 실행해 역할·스킬을 자동 인식시킨다.
```
mkdir -p .claude && cp -r agents .claude/agents && cp -r skills .claude/skills
```

---

**1. 확인**
> AGENTS.md, project/PRD_v03.md, project/DECISIONS.md를 읽고, 🟡 결정 중 단계 1 구현에 영향을 주는 것만 표로 정리해 줘. 코드는 만들지 마.

(대표가 🟡 항목을 확정하거나 기본값 승인)

**2. 계획** — lead-planner
> 단계 1(다이어리 MVP)을 1일 단위 작업으로 나눠 reports/PLAN-단계1.md에 저장해. 각 작업에 담당 역할, 스킬, 수용 기준, 선행 작업을 붙이고 첫 작업 1개만 골라.

**3. 골격** — frontend-app + backend-db
> project-bootstrap, supabase-migrations 스킬대로 app/과 supabase/를 만들고, project/schema.sql을 첫 마이그레이션으로 넣어. 합성 데이터 seed만 사용. 빌드·테스트 결과를 보고해.

**4. 권한 검증** — (새 대화) qa-reviewer
> project/tests/schema_test.sql을 로컬 Postgres에서 실행하고 결과를 그대로 보고해. 실패가 있으면 원인만 적고 고치지 마.

**5. 기능 반복** (작업마다 이 3줄을 반복)
> [구현] reports/PLAN-단계1.md의 <작업ID>를 해당 역할과 스킬로 구현해. 변경 파일 10개 이하, 테스트 포함.
> [검수·새 대화] qa-reviewer와 security-privacy로 <작업ID>를 독립 검수해. 두 계정 테스트 필수. 실행 못한 건 NOT RUN.
> [마감] 실패 항목 수정 후 같은 테스트 재실행, reports/에 결과 저장, 다음 작업 1개 제안.

**6. 단계 종료**
> qa-release-gates 스킬로 출시 차단 기준 7개를 판정하고, cost-guard 스킬로 예상 월 비용을 다시 계산해. 유료 전환·배포는 내 승인 전 하지 마.

---

## 막혔을 때
- "어떤 스킬을 써야 할지 모르겠다" → `python route.py <키워드>` (예: `python route.py 휴면`, `python route.py upload`)
- 에이전트가 기획서 v0.2 내용을 따르려 할 때 → "PRD_v03과 DECISIONS가 우선이야"
- 비용이 걱정될 때 → `python project/cost_model.py`
