---
name: era-recall-dataset
description: "그해 그 나라" 추억 자료(era_items)를 위키데이터·위키백과 등 출처 기반으로 구축·검수·갱신할 때 사용. 저작권 경계 규칙 포함.
---
# 그해 그 나라 추억 자료

## 목적
사용자가 2003년 챕터를 열면 "2003년 대한민국" 카드를 보여 기억을 끌어낸다. 사용자마다 AI를 부르지 않고 **미리 만든 데이터**를 조회한다(비용 ≈ 0).

## 저장 규칙 (DB 제약과 동일)
- 허용: 제목, 연도, 범주, 직접 쓴 요약(200자 이내), 출처 URL, 라이선스, 위키미디어 공용 이미지(이미지 라이선스 필수)
- 금지: 노래 가사, 영화·드라마 포스터와 스틸, 방송 캡처, 기사 원문, 상표 로고 이미지
- 대중문화 항목은 "제목 + 한 줄 설명 + 공식/위키 링크"까지만

## 범주
society(사회 사건) · pop_culture(노래·드라마·영화 제목) · tech(기기·서비스) · sports · school(교육 제도 변화) · food(유행 음식) · game · fashion

## 수집 파이프라인 (오프라인 스크립트, scripts/era/)
1. Wikidata SPARQL로 후보 수집 (CC0). 예: 2003년 대한민국 관련 사건
```sparql
SELECT ?item ?itemLabel ?date WHERE {
  ?item wdt:P17 wd:Q884; wdt:P585 ?date .
  FILTER(YEAR(?date) = 2003)
  SERVICE wikibase:label { bd:serviceParam wikibase:language "ko,en". }
} LIMIT 200
```
국가 Q-ID: 대한민국 Q884, 일본 Q17, 중국 Q148, 미국 Q30, 대만 Q865.
2. 위키백과 "연도별 대중문화" 문서 등은 링크만 저장(본문 텍스트 CC BY-SA → 복사 시 출처·동일조건 표기 의무. 우리는 요약을 직접 작성).
3. AI 배치(ai-gateway의 batch 모드, Flash-Lite Batch 50% 할인)로 후보 → 200자 요약 초안 + 범주 분류. 입력에는 공개 정보만(사용자 데이터 절대 금지).
4. 사람 검수: 출처를 열어 사실 대조 → 고정관념·비하 표현 검사 → status=published.
5. 연도당 15~30장 목표. 부족한 연도는 사용자 제안(status=draft, suggested_by) 검수로 채움.

## 표시
- 같은 국가·연도에서 범주별 1장씩 섞어 5장, "더 보기"
- 카드 하단 출처 표기: "출처: Wikidata (CC0)" / "참고: 위키백과 문서 링크"
- 페이지에 붙이면 `type: "era"` 객체로 eraItemId만 저장(내용 복사 금지 → 정정 시 자동 반영)

## 정정·신고
카드마다 "틀린 정보 신고" → reports(target_type='era_item') → 검수 중 status=review로 내리기.
