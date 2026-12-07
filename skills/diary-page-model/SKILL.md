---
name: diary-page-model
description: 다이어리 페이지의 layout JSON 구조, 유효 페이지 판정, 자동 저장·충돌 처리·오프라인 초안을 다룰 때 사용. 편집기·PDF·3D 액자가 모두 이 구조를 읽는다.
---
# 페이지 데이터 모델

## layout JSON v1 (pages.layout)
```jsonc
{
  "v": 1, "w": 1080, "h": 1440,
  "bg": { "itemId": "background.paper_01" },          // 선택
  "objects": [
    { "id": "o1", "type": "photo", "assetId": "<page_assets.id>",
      "x": 80, "y": 120, "w": 920, "h": 690, "rot": 0, "z": 1,
      "crop": { "x": 0, "y": 0.1, "w": 1, "h": 0.8 }, "frameItemId": null },
    { "id": "o2", "type": "text", "text": "…", "font": "font.default",
      "size": 40, "color": "#484052", "align": "left",
      "x": 80, "y": 860, "w": 920, "h": 300, "rot": 0, "z": 2 },
    { "id": "o3", "type": "sticker", "itemId": "sticker.flower_01",
      "x": 900, "y": 60, "w": 120, "h": 120, "rot": 12, "z": 3 },
    { "id": "o4", "type": "link", "linkId": 12, "x": 80, "y": 1200, "w": 920, "h": 160, "z": 4 },
    { "id": "o5", "type": "era", "eraItemId": 3456, "x": 600, "y": 1250, "w": 400, "h": 120, "z": 5 }
  ]
}
```
- 좌표는 가상 캔버스 기준 정수. 화면 배율은 렌더 시에만 적용.
- 본문 글(pages.body)과 화면 배치(objects의 text)는 분리: body는 검색·PDF 목차·자격 판정용 원문, text 객체는 꾸밈용. 첫 text 객체 생성 시 body로 채우되 이후 각각 수정 가능.
- `v`를 올릴 때는 `migrateLayout(v0) → v1` 순수 함수 + 단위 테스트.

## 유효 페이지 (건축 자격)
제목 있음 + 연도 확정(precision ≠ unknown) + (사진 1장 이상 또는 body 50자 이상) + content_hash 중복 아님. 서버 함수 `eligibility()`가 기준이고, 클라이언트 표시는 `my_eligibility()` 결과만 사용.

content_hash = SHA-256(제목 + body + 정렬된 asset sha256 목록). 클라이언트가 계산해 저장하고, 서버에서 재계산하는 트리거는 2단계에서 추가.

## 자동 저장
- 변경 후 3초 디바운스로 `update pages set layout=…, revision=…`(revision은 트리거가 +1)
- 저장 요청에 마지막으로 본 revision을 같이 보냄 → `where id=$1 and revision=$2` 0건이면 충돌
- 충돌 시: 서버본과 내 초안을 둘 다 보여주고 선택(기본: 내 것을 새 페이지 사본으로 저장). 절대 조용히 덮어쓰지 않는다.

## 오프라인 초안
IndexedDB `drafts` 스토어: { pageId, layout, body, baseRevision, updatedAt }. 온라인 복귀 시 위 충돌 규칙으로 동기화. 업로드 대기 사진은 Blob 그대로 보관.

## 수용 기준
- 다른 해상도 기기 2대에서 같은 배치
- 저장 중 앱 강제 종료 → 재실행 시 초안 복구
- 두 기기 동시 편집 → 충돌 화면, 데이터 유실 0
