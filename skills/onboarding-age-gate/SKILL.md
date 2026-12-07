---
name: onboarding-age-gate
description: 가입 직후 닉네임·국가·출생 연월 입력, 만 14세 미만 차단, 약관 동의 저장, 0살~현재 연도 챕터 계산을 구현할 때 사용.
---
# 온보딩과 연령 확인

## 화면 순서 (각 1화면, 뒤로가기 가능, 중간 이탈 시 입력값 로컬 보존)
1. 닉네임 (2~20자)
2. 국가 (검색형 목록, ISO alpha-2 저장. "가상 박물관 위치와 별개" 안내)
3. 출생 연·월 (일은 접힌 "선택" 영역, "본인만 볼 수 있음" 표시)
4. 약관·개인정보처리방침 필수 동의, 공개 검색 노출·연구 활용은 선택 동의(기본 해제)
5. 첫 장면 쓰기로 이동

## 연령 규칙 (DECISIONS D-09)
- 만 14세 미만: 가입 불가. DB 트리거(`check_profile_age`)가 최종 차단, UI는 안내만.
- 만 14~18세: 프로필에 계산값 저장하지 않고 필요 시 함수로 계산. 결제·티켓 판매·공개 검색 노출 버튼 비활성 + 서버에서도 거부.
- 나이 계산은 연·월 기준 보수적(해당 월 말일 출생 가정).

## 동의 저장
```ts
await supabase.from('consents').insert([
  { user_id, purpose: 'terms', version: TERMS_VERSION },
  { user_id, purpose: 'privacy', version: PRIVACY_VERSION },
  ...(publicSearch ? [{ user_id, purpose: 'public_search', version: PRIVACY_VERSION }] : []),
]);
```
약관 버전이 바뀌면 다음 로그인 때 재동의 화면.

## 연도 챕터
챕터는 저장하지 않는다. `birth_year..현재연도` 배열을 화면에서 만들고, 각 연도에 `pages` 개수를 집계해 표시. 0살 = 출생 연도.
```ts
const years = Array.from({ length: thisYear - birthYear + 1 }, (_, i) => birthYear + i);
```

## 수용 기준
- 만 13세 연월 입력 시 가입 실패 메시지, profiles 행 없음
- 온보딩 중 앱 종료 후 재실행 → 입력값 유지
- 동의 기록 2건 이상 저장, 선택 동의 기본 해제
