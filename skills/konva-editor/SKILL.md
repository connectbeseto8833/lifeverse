---
name: konva-editor
description: react-konva로 다꾸 편집 화면(선택·드래그·두 손가락 확대/회전·레이어·잠금·스냅·실행 취소)을 구현할 때 사용.
---
# Konva 편집기

## 구성
- `<Stage>` 크기 = 화면 폭에 맞춘 배율. 내부 좌표는 1080×1440 고정: `scale = viewWidth / 1080`.
- 레이어 2개: 내용 레이어(objects), UI 레이어(Transformer, 가이드선). 배경은 내용 레이어 맨 아래 고정 Rect.
- 선택: 탭 → `Transformer.nodes([node])`. 잠긴 객체는 `draggable=false`, Transformer 미부착.

## 제스처 상태 기계 (페이지 확대 vs 객체 조작 충돌 방지)
```
IDLE ─탭(객체)→ SELECTED ─드래그→ MOVING ─손뗌→ SELECTED
SELECTED ─두 손가락(객체 위)→ OBJ_PINCH(확대·회전) ─손뗌→ SELECTED
IDLE/SELECTED ─두 손가락(빈 곳)→ PAGE_ZOOM ─손뗌→ 이전 상태
SELECTED ─빈 곳 탭→ IDLE
```
- 멀티터치 중 드래그 허용: `Konva.hitOnDragEnabled = true`
- 두 손가락 거리비로 scale, 각도차로 rotation 계산. 최소 크기 40px, 최대 3000px.
- 스냅: 페이지 중앙선·여백(80px)·다른 객체 가장자리 ±8px 이내면 맞춤 + 가이드선.
- 미세 이동: 선택 상태에서 방향 버튼(1px / 10px).

## 실행 취소
- 명령 단위로 layout 스냅샷 대신 **변경 패치** 저장(immer의 `produceWithPatches`). 최대 100단계.
- 드래그 중 매 프레임 저장하지 말고 dragend/transformend에서 1건.

## 성능
- 사진 노드는 화면 배율에 맞춘 해상도 이미지 사용(원본 2048px를 그대로 1/3 크기로 그리지 않기).
- 드래그 중 `layer.batchDraw()`만. 그림자·필터는 정지 상태에서만 캐시(`node.cache()`).
- 객체 50개 + 사진 10장에서 중저가 안드로이드 30fps 확인.

## 렌더 출력 (PDF·썸네일·3D 액자)
`stage.toDataURL({ pixelRatio: targetWidth / (1080*scale) })` 로 원하는 해상도. 오프스크린 Stage를 1080 기준으로 만들어 쓰면 화면 상태와 무관.

## 접근성
캔버스 옆에 객체 목록(레이어 패널)을 일반 DOM 리스트로 제공: 선택·순서 변경·삭제·잠금을 스크린리더와 키보드로 가능하게.
