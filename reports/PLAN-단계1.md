# 단계 1 · 다이어리 MVP 일별 작업 계획

기준은 AGENTS.md, PRD_v03.md §§5–6·9·11, DECISIONS.md, START.md다. 10주 × 주 20시간을 평일 5일로 나눠 **50작업일, 하루 약 4시간**으로 계획한다. 일차는 작업 순서이며, 선행 작업이 통과한 뒤 하루에 한 작업씩 진행한다. 각 작업은 테스트와 보고를 포함해 변경 파일 10개 이하다. 의존성 잠금 파일도 변경 파일 수에 포함한다.

담당은 `agents/<이름>.md`, 스킬은 `skills/<이름>/SKILL.md`를 뜻한다. 표의 테스트는 각 작업의 수용 기준이다. 구현자와 독립 검수자는 별도 대화에서 작업한다. 권한 변경은 두 합성 계정으로 허용·거부를 확인하고, 실행하지 못한 테스트는 NOT RUN으로 기록한다. 작업 결과는 `reports/<ID>-<날짜>.md`에 남긴다.

## 1–2주 · 기반과 온보딩

| ID / 일차 | 작업 | 담당 | 스킬 | 수용 기준 | 선행 |
|---|---|---|---|---|---|
| P1-01 / 1 | 로컬 Supabase 초기 마이그레이션 | backend-db | supabase-migrations, project-bootstrap | 첫 마이그레이션이 project/schema.sql과 동일하고 빈 로컬 DB에 적용된다. 시드는 합성 데이터만 쓰며 운영 연결 정보가 없다. | 없음 |
| P1-02 / 2 | 초기 스키마 독립 검수 | qa-reviewer | qa-release-gates, rls-policy-patterns | 별도 대화에서 로컬 SQL 31개 결과를 기록한다. 실패 시 재현과 원인을 남기고 다음 구현 진입을 보류한다. | P1-01 |
| P1-03 / 3 | React·Vite·TypeScript 앱 골격 | frontend-app | project-bootstrap | 최소 앱의 build·typecheck·Vitest 스모크가 통과한다. | P1-02 |
| P1-04 / 4 | PWA 설치 셸과 한국어·영어 라우팅 | frontend-app | project-bootstrap, pwa-capacitor-release | 설치 가능성이 확인되고 오프라인에서 셸이 열린다. 한국어 기본·영어 대체가 동작하고 개인 API 응답은 캐시되지 않는다. | P1-03 |
| P1-05 / 5 | 인증 클라이언트·환경 변수·세션 경계 | frontend-app | project-bootstrap, social-login | 공개 클라이언트 설정만 사용한다. 비로그인 접근은 로그인으로 이동하고 빌드에 서버 비밀키가 없다. | P1-04 |
| P1-06 / 6 | OAuth 콜백과 Google 로그인 | frontend-app | social-login | 테스트 환경에서 로그인·콜백·로그아웃과 취소 복귀를 확인한다. | P1-05 |
| P1-07 / 7 | Kakao·Apple 로그인 연결 | frontend-app | social-login | 두 제공자의 로그인과 취소를 검증하고 이메일/비밀번호 입력은 제공하지 않는다. 테스트 자격 증명이 없으면 해당 검증을 NOT RUN으로 남긴다. | P1-06 |
| P1-08 / 8 | 프로필·동의·연령 서버 검증 | backend-db | onboarding-age-gate, rls-policy-patterns | 14세 미만 프로필 완료를 거부한다. 출생일은 소유자만 읽고, 동의 버전 저장과 미성년 공개 검색 제한을 확인한다. | P1-02 |
| P1-09 / 9 | 온보딩 화면과 첫 장면 진입 | frontend-app | onboarding-age-gate, social-login | 닉네임·국가·출생 연월·언어·동의 입력을 검증한다. 출생일·소개는 선택이고 완료 시 첫 장면으로 이동한다. | P1-07, P1-08 |
| P1-10 / 10 | 가입·온보딩 독립 검수 | security-privacy | onboarding-age-gate, qa-release-gates | 합성 계정으로 제공자별 흐름, 만 14세 경계, 직접 요청 우회 차단과 타 계정 출생일 비노출을 확인한다. | P1-09 |

## 3–4주 · 다이어리와 미디어

| ID / 일차 | 작업 | 담당 | 스킬 | 수용 기준 | 선행 |
|---|---|---|---|---|---|
| P1-11 / 11 | 페이지 데이터·소유권 계약 | backend-db | diary-page-model, rls-policy-patterns | 소유자 생성·조회·수정과 타 계정 비공개 접근 거부를 SQL로 확인한다. 날짜 정확도와 레이아웃 버전 계약을 기록한다. | P1-02 |
| P1-12 / 12 | 홈 타임라인·연도 챕터 | frontend-app | diary-page-model | 출생 연도부터 올해까지 빈 해도 DB 행 없이 보이고, 어느 연도든 바로 열 수 있다. | P1-10, P1-11 |
| P1-13 / 13 | 첫 장면 작성·페이지 보기 | frontend-app | diary-page-model | 제목·연도로 생성하고, 선택 날짜·장소·사람·태그·본문을 저장한 뒤 다시 열 수 있다. 글 5,000자 한계를 확인한다. | P1-12 |
| P1-14 / 14 | 유효 페이지 진행률 표시 | backend-db | diary-page-model | 확정 연도와 사진 1장 또는 글 50자 조건, 제목 필수 및 중복 제외를 합성 데이터로 검증한다. | P1-11 |
| P1-15 / 15 | 진행률·날짜 정확도 UI | frontend-app | diary-page-model | 홈에 10개 연도·100페이지 진행률이 표시되고, 연·월·일·정확히 기억 안 남 입력이 해당 정확도로 복원된다. | P1-13, P1-14 |
| P1-16 / 16 | 링크 저장과 한도 | backend-db | diary-page-model, rls-policy-patterns | 지원 URL의 저장·삭제, 페이지당 5개 한도, 타 계정 링크 변경 거부를 확인한다. | P1-11 |
| P1-17 / 17 | 링크 카드와 실패 상태 | frontend-app | diary-page-model | 링크 추가·삭제와 카드 표시가 동작하며 미리보기 실패 시에도 안전한 URL로 열 수 있다. | P1-13, P1-16 |
| P1-18 / 18 | 사진 업로드·열람 권한 | backend-db | photo-upload-r2, rls-policy-patterns | 소유권·유형·용량·10장 한도를 서버에서 확인한다. 테스트 환경에서 타 계정의 비공개 사진 URL 접근을 거부한다. | P1-11 |
| P1-19 / 19 | 사진 추가·제거 화면 | frontend-app | photo-upload-r2, diary-page-model | 테스트 사진 10장을 추가하고, 11번째와 실패한 업로드를 안내한다. 재시도와 제거 후 다시 열어 상태를 확인한다. | P1-13, P1-18 |
| P1-20 / 20 | 페이지·미디어 독립 권한 검수 | security-privacy | rls-policy-patterns, photo-upload-r2, qa-release-gates | 두 계정으로 페이지·링크·사진의 직접 접근과 변조를 시험한다. 설정한 공개 범위를 DB와 사진 접근 경로에서 일관되게 적용한다. | P1-15, P1-17, P1-19 |

## 5–6주 · 2D 편집과 꾸미기

| ID / 일차 | 작업 | 담당 | 스킬 | 수용 기준 | 선행 |
|---|---|---|---|---|---|
| P1-21 / 21 | 1080×1440 캔버스와 레이아웃 로딩 | editor-2d | konva-editor, diary-page-model | 같은 페이지를 모바일·데스크톱에서 같은 가상 좌표로 렌더링하고 기존 레이아웃을 연다. | P1-20 |
| P1-22 / 22 | 이동·크기 조절·회전 | editor-2d | konva-editor | 사진·텍스트의 드래그와 모바일 두 손가락 확대·회전을 검증한다. | P1-21 |
| P1-23 / 23 | 레이어 순서·잠금 | editor-2d | konva-editor | 순서 변경이 화면에 반영되고 잠긴 요소는 이동·회전되지 않는다. | P1-22 |
| P1-24 / 24 | 실행 취소·재실행 | editor-2d | konva-editor | 추가·이동·삭제·레이어 변경을 되돌리고 다시 적용할 수 있다. | P1-23 |
| P1-25 / 25 | 3초 자동 저장과 상태 표시 | editor-2d | konva-editor, diary-page-model | 연속 편집이 3초 디바운스로 저장되고 새로고침 후 마지막 저장본을 복원한다. 실패가 화면에 표시된다. | P1-24 |
| P1-26 / 26 | 저장 재시도·충돌 복구 | editor-2d | konva-editor, qa-release-gates | 네트워크 단절·빠른 재편집·동시 편집에서 조용히 덮어쓰지 않으며, 미저장 변경을 복구하거나 충돌 양쪽을 보존한다. | P1-25 |
| P1-27 / 27 | 무료 기본 꾸미기 카탈로그 | content-memory | items-entitlements, moderation-rights | 30개 기본 세트 기본값의 출처와 사용 권한을 기록한다. 카탈로그와 지급 설정을 바꿀 수 있다. | P1-21 |
| P1-28 / 28 | 기본 세트 지급과 캔버스 적용 | editor-2d | items-entitlements, konva-editor | 무료 지급이 중복되지 않고 스티커·프레임·테이프·글꼴을 적용한 페이지가 다시 열린다. DB 계약은 backend-db와 먼저 확인한다. | P1-26, P1-27 |
| P1-29 / 29 | 자동 레이아웃 추천 10종 | editor-2d | autolayout-templates, konva-editor | 사진 수·비율·글 길이에 따라 10종에서 추천한다. 수동 좌표를 보존하고 대표 입력에서 중첩·잘림을 검사한다. | P1-26 |
| P1-30 / 30 | 편집 독립 검수 | qa-reviewer | qa-release-gates, konva-editor | 모바일 제스처와 사진 10장, 저장 후 새로고침, 오프라인 복구, 두 계정의 권한 회귀를 확인한다. | P1-28, P1-29 |

## 7–8주 · 기억 회상과 내보내기

| ID / 일차 | 작업 | 담당 | 스킬 | 수용 기준 | 선행 |
|---|---|---|---|---|---|
| P1-31 / 31 | 기억 질문 시드 구조와 검증 | backend-db | memory-prompts, supabase-migrations | 생애 단계·언어·공개 상태 검증과 시드 재적용을 확인한다. | P1-02 |
| P1-32 / 32 | 질문 초안·검수 배치 정의 | content-memory | memory-prompts | PRD의 한국어·영어 300문항 목표를 생애 단계별로 배분하고 전환점·민감도·번역 대응 검수 기준을 기록한다. | P1-31 |
| P1-33 / 33 | 질문 편집·승인과 응답 권한 | backend-db | memory-prompts, moderation-rights, rls-policy-patterns | 승인된 질문만 노출되고 응답은 소유자가 읽는다. 질문 팩 집계에 언어별 누락이 표시된다. | P1-32 |
| P1-34 / 34 | 기억 질문 화면 | frontend-app | memory-prompts | 생애 단계별 질문이 보이고 건너뛰기·기억 안 남·해당 없음·답하기 싫음을 선택할 수 있다. 응답이 첫 장면 작성으로 이어진다. | P1-30, P1-33 |
| P1-35 / 35 | 추억 자료 2개국 선정과 수집 규칙 | content-memory | era-recall-dataset, moderation-rights | D-14 후보에서 선정한 2개국과 근거, 연도별 커버리지, 출처·라이선스 검수 규칙을 문서화한다. | P1-02 |
| P1-36 / 36 | 추억 카드 수집·검증 배치 | content-memory | era-recall-dataset, moderation-rights | 두 나라의 오프라인 수집 흐름을 시험하고 출처·라이선스 누락과 금지 저작물을 격리한다. 결측 연도와 검수 대기량을 집계한다. | P1-35 |
| P1-37 / 37 | 카드 승인·사용자 제안 권한 | backend-db | era-recall-dataset, moderation-rights, rls-policy-patterns | 출처·라이선스가 있는 승인 카드만 노출되고 사용자 제안은 검수 전 공개되지 않는다. | P1-36 |
| P1-38 / 38 | 챕터 추억 카드·스티커·제안 화면 | frontend-app | era-recall-dataset, memory-prompts | 설정된 국가와 연도의 승인 카드를 표시하고 출처를 열 수 있다. 스티커 삽입과 제안 접수를 확인한다. | P1-34, P1-37 |
| P1-39 / 39 | 브라우저 PDF 내보내기 | frontend-app | export-pdf-zip | 표지·목차·쪽 번호와 내 페이지가 들어간 PDF를 기기에서 생성한다. 페이지 수·순서와 빈 다이어리를 검증한다. | P1-30 |
| P1-40 / 40 | 사진·페이지 ZIP 내보내기 | frontend-app | export-pdf-zip, photo-upload-r2 | ZIP에 접근 가능한 원본 사진과 pages.json이 들어간다. 누락·타 계정 데이터 접근·사진 없는 내보내기를 검사한다. | P1-39 |

## 9–10주 · 운영 기능과 단계 종료

| ID / 일차 | 작업 | 담당 | 스킬 | 수용 기준 | 선행 |
|---|---|---|---|---|---|
| P1-41 / 41 | 휴면 판정·복귀 DB 작업 | backend-db | dormancy-lifecycle, supabase-migrations | 가상 시계로 9개월 휴면, 12개월 예고, 로그인 복귀, PLUS/보관권 예외와 만료 기준을 확인한다. | P1-02 |
| P1-42 / 42 | 휴면 안내 큐·앱 배너 | backend-db | dormancy-lifecycle, email-outbox | 12개월 예고와 예고 23일 후 최종 안내가 각각 한 번 기록되고 배너 상태를 조회할 수 있다. 실제 메일 대신 테스트 어댑터를 사용한다. | P1-41 |
| P1-43 / 43 | 삭제 유예·사진 접근 차단 검증 | backend-db | dormancy-lifecycle, photo-upload-r2, rls-policy-patterns | 예고 30일 경계, 로그인 취소, PLUS 제외, 재시도 멱등성과 사진 URL 차단을 검증한다. 삭제 작업은 드라이런으로 확인하고 실제 데이터 삭제는 대표 승인에 둔다. | P1-42 |
| P1-44 / 44 | 설정·공개 범위·휴면 안내 화면 | frontend-app | dormancy-lifecycle, diary-page-model, export-pdf-zip | 기본 비공개, 페이지 공개 범위 변경, 휴면 안내에서 내보내기 진입, 탈퇴 확인 및 요청 흐름을 합성 계정으로 검증한다. | P1-20, P1-40, P1-43 |
| P1-45 / 45 | 기본 관리자 승인 화면 | frontend-app | moderation-rights, memory-prompts, era-recall-dataset | 질문·카드 승인 상태와 아이템·신고 관리, 사용자 상태 조회를 점검한다. 관리자 권한을 서버가 판정하고 미신고 본문은 열람할 수 없다. | P1-33, P1-37, P1-44 |
| P1-46 / 46 | 콘텐츠 재고·출처 최종 검수 | content-memory | memory-prompts, era-recall-dataset, moderation-rights | 승인된 한·영 질문 300문항 목표와 두 나라의 1950~2026년 연도당 15~30장 목표를 집계한다. 미달·미검수 분량은 공개하지 않고 단계 종료 판정에 넘긴다. | P1-38, P1-45 |
| P1-47 / 47 | 출시 차단 기준 독립 검수 | qa-reviewer | qa-release-gates, rls-policy-patterns | PRD §11의 **8개** 기준을 검토한다. 단계 1 적용 항목은 증빙을 남기고, 미실행과 단계 밖을 구분한다. 실패가 있으면 단계 종료를 보류한다. | P1-40, P1-43, P1-45, P1-46 |
| P1-48 / 48 | 비용 재계산·베타 측정 점검 | ops-cost | cost-guard, qa-release-gates | 예상 월 비용과 무료 한도 가정을 기록한다. 베타 인원·유실·타 계정 접근·7일 재방문 집계 방법과 기준을 검증한다. | P1-47 |
| P1-49 / 49 | 발견 결함 수정·독립 재검수 | qa-reviewer | qa-release-gates, rls-policy-patterns | 해당 구현 역할이 차단 결함을 수정하면 별도 대화에서 같은 테스트를 다시 실행한다. 하루 초과분은 별도 일일 작업으로 보완한다. | P1-47 |
| P1-50 / 50 | 베타 증빙과 단계 2 진입 판정 | lead-planner | qa-release-gates, cost-guard | 베타 30명·유실 0·타 계정 접근 0·7일 재방문 30% 이상을 실측 증빙으로 판정한다. 관측 기간이 남았거나 승인·차단 결함이 미해결이면 판정을 보류한다. | P1-48, P1-49 |

## 범위와 일정 가정

- D-04 PLUS 활성·보관권 예외는 정책 설정으로 둔다. D-12 무료 30개는 기본 카탈로그로 설정하며 구매·가격 구현은 단계 2 상점으로 넘긴다. D-14 UI는 한·영, 추억 자료는 후보 5개국에서 단계 1의 2개국을 선정하고 설정으로 관리한다.
- PRD §9에 따라 지도·박물관·상점·PLUS는 후속이다. 층·초대·정원·예약·행사는 단계 3 이후에 다룬다. D-15·D-16·D-17·D-20은 ⛔ 상태이며 구현 작업을 배정하지 않았다.
- 추억 자료는 두 나라 77개 연도 기준 2,310~4,620장 규모다. 배치 수집과 사람 검수를 전제로 하며 P1-36 집계로 처리량을 확인한다. 하루 단위의 검수 회차가 더 필요하면 추가하고 부족한 분량을 완료로 기록하지 않는다. 7일 재방문 관측은 유효한 베타 시작 후 진행하며 대기 기간은 작업일과 별개다.
- 유료 연결·운영 배포·운영 DB 마이그레이션·실제 메일 발송·데이터 삭제는 대표 승인 뒤에 진행한다. 계획의 검증은 로컬 또는 승인된 테스트 환경에서 합성 데이터로 수행한다.

**다음에 할 1개 — P1-01 로컬 Supabase 초기 마이그레이션 (backend-db).**
