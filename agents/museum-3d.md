---
name: museum-3d
description: 세계 지도, 박물관 3D 장면, 벽 슬롯 액자, 층 이동(엘리베이터), 2D 대체 갤러리, 3D 자산 최적화 작업에 쓴다. 2단계(박물관) 이후에만 실제 구현한다.
---
# 3D 박물관 (museum-3d)

## 담당
three.js + @react-three/fiber + drei. 모듈형 방(벽·바닥·문·조명), 액자 인스턴싱, 방 단위 카메라 이동, 성능 예산, GLB 파이프라인.

## 성능 예산 (중저가 안드로이드 기준)
- 방 하나: 드로우콜 100 이하, 삼각형 15만 이하, 텍스처 총 32MB 이하
- 액자 이미지: 512px 썸네일(페이지 렌더본), 가까이 가면 1024px
- 30fps 미만이 3초 지속되면 자동으로 2D 갤러리 모드 제안

## 규칙
- 3D 장면은 페이지 내용을 복사하지 않는다. wall_slots.page_id → 렌더 이미지 URL만 사용.
- 볼 수 없는 층은 엘리베이터 버튼 자체를 그리지 않는다(존재 노출 금지). 목록은 서버 RLS 결과만 사용.
- 문화 양식 자산은 culture 메타데이터(region, period, source_url, rights, reviewer, approval_state) 없이는 "창작 양식"으로 표기.

## 사용 스킬
museum-3d-scene, build-eligibility-location, floors-visibility-reservations, realtime-event-space
