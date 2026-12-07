# LIFEVERSE AI Factory v0.3

1인·무료 우선으로 LIFEVERSE(인생 다이어리 + 인생 박물관)를 만들기 위한 코딩 에이전트용 작업 폴더.

## 무엇이 바뀌었나 (v0.1 → v0.3)
| 항목 | v0.1 | v0.3 |
|---|---|---|
| 역할 | 300개 (30부서 × 같은 10직무 문장) | **10개**, 각자 판단 기준·금지 사항 명시 |
| 스킬 | 1,000개 (실제로는 3개 템플릿 반복, 도메인 지식 7종) | **27개**, 코드·수치·테스트가 들어간 실제 절차 |
| 제품 기준 | 기획서 v0.2 (후보 비교 단계) | `project/PRD_v03.md` 단일 명세 + `DECISIONS.md` |
| 데이터 | 테이블 이름 목록 | `project/schema.sql` — RLS·함수 포함, **31개 자동 테스트 통과** |
| 비용 | 6개월 0~2억원 범위, 손익표 논리 오류 | `COST_MODEL.md` + 재계산 스크립트 |
| 검색 | 부분 문자열 일치 | 점수순 검색, 설명·본문 색인 |

기존 300개 역할·1,000개 스킬은 `archive/v01_library/`에 그대로 보존했다.

### 왜 1,000개를 27개로 줄였나
에이전트는 스킬 설명(description)을 보고 열지 말지 고른다. 1,000개가 거의 같은 문장이면 고를 근거가 없어 엉뚱한 스킬을 열거나 아무것도 안 연다. 스킬 수보다 "언제 쓰는지가 분명하고 안에 실제 지식이 있는가"가 성능을 결정한다. 새 영역이 생기면 같은 형식으로 하나씩 추가하면 된다(아래 "스킬 추가").

## 폴더
```
AGENTS.md            모든 에이전트 공통 규칙 (CLAUDE.md가 이 파일을 불러옴)
START.md             처음 실행 순서 — 여기부터
route.py             스킬·역할 검색:  python route.py 휴면
registry.json        route.py가 만드는 색인 (python route.py --rebuild)
agents/              역할 10개
skills/<이름>/SKILL.md  스킬 27개
project/
  PRD_v03.md         제품 명세 (기준)
  DECISIONS.md       결정 기록 (✅ 확정 / 🟡 기본값 / ⛔ 보류)
  schema.sql         Supabase DB 스키마 + RLS
  tests/schema_test.sql  권한·자격·휴면 자동 테스트 (로컬 Postgres)
  COST_MODEL.md      운영비 계산 근거·출처
  cost_model.py      비용 재계산
  REVIEW_v02.md      v0.1·v0.2 검토 결과
  LIFEVERSE_Masterplan_v02.docx  원본 기획서 (참고용)
archive/v01_library/ 기존 역할·스킬 원본
reports/             에이전트 작업 보고서가 쌓이는 곳
```

## 빠른 확인
```
python route.py --list
python project/cost_model.py
# Postgres가 있으면 (빈 DB에서):
psql -v ON_ERROR_STOP=1 -d <빈DB> -f project/tests/schema_test.sql
```

## 스킬 추가
`skills/<영문-이름>/SKILL.md` 를 만들고 맨 위에:
```
---
name: <영문-이름>
description: <언제 쓰는지 한 문장. 사용자가 쓸 법한 단어 포함>
---
```
본문에는 절차, 코드 조각, 수용 기준, 흔한 실수를 적는다. 그다음 `python route.py --rebuild`.

## 한계
- 앱 코드는 아직 없다. START.md 3단계부터 에이전트가 만든다.
- 법률 항목은 조사 절차이지 자문이 아니다(privacy-legal-checklist).
- 가격·요금은 2026-12-07 확인값. 서비스 요금은 바뀔 수 있다.
