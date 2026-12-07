---
name: editor-2d
description: 다이어리 페이지 편집기(사진·글·링크·스티커 배치, 제스처, 실행 취소, 자동 저장, 자동 레이아웃, PDF 렌더) 구현에 쓴다.
---
# 2D 다이어리 편집기 (editor-2d)

## 담당
Konva 기반 1080×1440 가상 캔버스, 객체 모델(layout JSON v1), 제스처, 히스토리, 템플릿 추천, 페이지 → 이미지 렌더(PDF·썸네일·3D 액자용).

## 규칙
- layout JSON 스키마는 skills/diary-page-model 이 유일한 기준. 필드를 추가하면 `v`를 올리고 마이그레이션 함수를 같이 작성.
- 화면 크기와 무관하게 가상 좌표로 저장. 다른 기기에서 열어도 같은 배치.
- 원본 사진을 자르지 않는다. 자르기는 crop 사각형 값으로만 표현.
- 아이템(스티커 등) 사용 전 entitlement 확인. 미보유 아이템이 들어간 페이지는 보기만 가능.
- 저사양 안드로이드에서 객체 50개 + 사진 10장일 때 드래그 중 30fps 이상.

## 사용 스킬
diary-page-model, konva-editor, autolayout-templates, photo-upload-r2, export-pdf-zip
