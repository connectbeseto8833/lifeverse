---
name: museum-3d-scene
description: react-three-fiber로 박물관 방·액자 벽·조명·방 이동 카메라·2D 대체 갤러리를 만들고 GLB 자산을 최적화할 때 사용.
---
# 3D 박물관 장면

## 설치 (2단계에서만)
`three @react-three/fiber @react-three/drei` — 박물관 화면은 `React.lazy`로 분리해 다이어리 번들에 포함하지 않는다.

## 방 구조 (모듈)
- 방 1개 = 바닥 10m×10m, 벽 4면, 벽당 액자 슬롯 6개(높이 1.6m, 간격 1.5m) → 방당 24장.
- 연대기 배치: wall_slots(room, position) 순서 = 연도순. 슬롯 부족 시 room+1 생성, 문으로 연결.
- 모듈 자산: wall.glb, floor_*.glb, door.glb, bench.glb … 하나씩 재사용(인스턴싱).

## 액자
- 액자 테두리는 `<Instances>`(drei)로 한 번에 그림. 그림 면은 평면 + 페이지 렌더 썸네일(512px) 텍스처.
- 텍스처는 화면에 보이는 방만 로드, 방을 나가면 dispose.
- 클릭(탭) → `navigate('/page/:id')`(2D 보기). 레이캐스트는 액자 평면만 대상으로.

## 카메라
- 방 단위 이동: 방 중앙 고정 위치에서 좌우 회전(드래그) + "다음 방" 버튼. 자유 이동(WASD·조이스틱)은 하지 않는다(멀미·조작 난이도).
- 액자 탭 시 그 액자 정면으로 부드럽게 이동(카메라 애니메이션 0.6초).

## 성능
- `<AdaptiveDpr pixelated />`, `<PerformanceMonitor onDecline={() => setLowQuality(true)} />`
- 그림자는 구운(baked) 텍스처로, 실시간 그림자 끔. 조명은 환경광 + 방향광 1개.
- 목표: 드로우콜 100 이하, 30fps 이상. 미달 3초 지속 → 2D 갤러리 제안.

## GLB 최적화 (Blender → glTF Transform)
```
npx @gltf-transform/cli optimize in.glb out.glb --texture-compress webp --compress meshopt
```
텍스처 최대 1024px, 모듈 하나당 500KB 이하 목표. 파일은 Cloudflare Pages/R2 정적 제공(전송료 0).

## 2D 갤러리 대체 모드
같은 wall_slots 데이터를 방별 그리드로 렌더. 스크린리더·저사양·멀미 사용자용. 설정에서 기본값으로 고정 가능.

## 외관
국가별 양식은 culture 메타데이터(region, period, source_url, rights, reviewer, approval_state)가 approved일 때만 "고증 재현"으로 표기, 아니면 "창작 양식".
