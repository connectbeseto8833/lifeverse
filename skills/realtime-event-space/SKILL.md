---
name: realtime-event-space
description: 온라인 전시회·팬 생일카페(생카) 행사 공간에서 현재 접속자 수, 실시간 메시지 벽, 방명록을 Supabase Realtime으로 구현할 때 사용. 비용 폭증을 막는 제한 포함.
---
# 행사 공간 실시간 기능

## 범위 (DECISIONS D-10)
- 할 것: 현재 접속자 수(presence), 실시간 응원 메시지 벽(broadcast), 방명록(DB 저장), 포토존(허락 이미지)
- 안 할 것: 아바타 위치·동작 동기화, 음성·영상 채팅
- 이유: 위치 동기화는 메시지가 접속자 수의 제곱으로 늘어 비용이 급증한다(Supabase Realtime 메시지 500만 건 초과분 $2.50/백만, 동시접속 500 초과분 $10/1,000 — COST_MODEL 참조).

## 구현
```ts
const ch = supabase.channel(`event:${eventId}`, { config: { presence: { key: userId } } });
ch.on('presence', { event: 'sync' }, () => setCount(Object.keys(ch.presenceState()).length))
  .on('broadcast', { event: 'cheer' }, ({ payload }) => pushToWall(payload))
  .subscribe(async (s) => { if (s === 'SUBSCRIBED') await ch.track({ at: Date.now() }); });
// 보내기: 클라이언트 1초 1건 제한 + 서버 측 검증용으로 guestbook 저장은 별도
ch.send({ type: 'broadcast', event: 'cheer', payload: { nick, text: text.slice(0, 100) } });
```
- 화면에는 최근 50개만 유지. 1,000명 이상 행사는 메시지를 "초당 최대 10개 표시"로 샘플링.
- 영구 보관할 메시지는 guestbook 테이블에 insert(RLS: 본인 작성만, 숨김 처리 가능).
- 탭이 백그라운드로 가면 채널 해제(`supabase.removeChannel(ch)`) → 동시접속 비용 절감.

## 안전
- 비공식 팬 행사는 제목 옆 "비공식" 배지 고정(is_official=false, 운영자만 변경 가능 — RLS로 강제됨).
- 금칙어 필터(클라이언트 1차) + 신고 버튼 → reports. 신고 3건 이상 메시지는 자동 숨김 후 검토.
- 아티스트 사진은 업로드 시 "권리 보유/허락받음" 체크 필수, 신고(portrait/copyright) 시 즉시 비공개.
- 만 18세 미만 주최 불가, 참여는 가능(개인정보 입력 요구 금지).
- 행사 종료(ends_at) 후 읽기 전용, 30일 뒤 주최자가 보관/비공개 선택.

## 테스트
- 브라우저 10개 동시 접속 → 접속자 수 일치, 종료 시 감소
- 초당 5회 전송 시도 → 1회만 전송
- 비공식 행사를 주최자가 is_official=true로 수정 시도 → 실패
