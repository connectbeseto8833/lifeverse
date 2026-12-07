---
name: photo-upload-r2
description: 사진을 기기에서 압축·EXIF 제거·썸네일 생성 후 Cloudflare R2에 서명 URL로 직접 올리고, 비공개 사진을 서명 GET URL로 보여줄 때 사용.
---
# 사진 업로드 (기기 압축 → R2 직접 업로드)

## 흐름
1. 사용자가 사진 선택
2. 기기에서 디코드 → 캔버스에 다시 그림(이 과정에서 EXIF·GPS가 제거됨) → 긴 변 2048px로 축소
3. `canvas.toBlob(cb, 'image/webp', 0.82)` 결과의 `blob.type`이 webp가 아니면(일부 Safari) JPEG 0.82로 재시도
4. 같은 방식으로 긴 변 512px 썸네일
5. SHA-256 해시 계산(`crypto.subtle.digest`) → 같은 사진 중복 업로드 방지
6. Edge Function `sign-upload` 호출: { page_id, mime, bytes, sha256 } → 서버가 page 소유 확인 후 키 `u/{uid}/{uuid}.webp` 와 5분 만료 PUT URL 2개 반환
7. 클라이언트가 R2에 PUT (진행률 표시, 실패 시 3회 재시도)
8. 성공 후 `page_assets` insert

## Edge Function 서명 예 (Deno)
```ts
import { AwsClient } from 'npm:aws4fetch';
const r2 = new AwsClient({ accessKeyId: Deno.env.get('R2_KEY')!, secretAccessKey: Deno.env.get('R2_SECRET')!, service: 's3', region: 'auto' });
const url = new URL(`https://${Deno.env.get('R2_ACCOUNT')}.r2.cloudflarestorage.com/${BUCKET}/${key}`);
url.searchParams.set('X-Amz-Expires', '300');
const signed = await r2.sign(new Request(url, { method: 'PUT' }), { aws: { signQuery: true } });
return signed.url;
```
- 요청자 JWT로 Supabase 클라이언트를 만들어 `pages`를 조회 → 행이 없으면 403 (RLS가 소유권 판단).
- bytes 상한 15MB, mime 화이트리스트(webp/jpeg/png/avif).

## 보기
- 공개 페이지 사진: R2 커스텀 도메인 + Cloudflare 캐시 (고정 URL)
- 비공개·초대 사진: Edge Function `sign-view`가 RLS로 열람 가능 여부 확인 후 5분 GET URL
- 비공개 키를 추측할 수 없도록 UUID v4 사용, 버킷 목록(list) 공개 금지

## 삭제
페이지 삭제 → page_assets cascade → outbox(`r2_delete_prefix` 또는 개별 키) → 작업자가 R2 DeleteObject (삭제 요청은 R2 무료 작업).

## 수용 기준
- 업로드 파일에 GPS EXIF 없음 (exifr로 검사)
- 4000×3000 JPEG 5MB → 결과 500KB 이하
- B 계정이 A의 비공개 사진 키로 sign-view 요청 → 403
- 비행기 모드 업로드 → 대기열 저장 → 온라인 복귀 시 자동 재개
