---
name: ai-gateway
description: AI 기능(글 다듬기, 다음 질문 추천, 추억 자료 배치 생성)을 서버 Edge Function 하나로 모아 호출·제한·비용 기록할 때 사용. 개인 기록의 학습 사용을 막는 규칙 포함.
---
# AI 게이트웨이

## 원칙
1. 클라이언트는 AI API를 직접 부르지 않는다. Edge Function `ai` 하나만 경유(키 보호·제한·로그).
2. **유료 등급만 사용.** Gemini 무료 등급은 입력을 제품 개선에 사용하고 유료 등급은 사용하지 않는다(https://ai.google.dev/gemini-api/docs/pricing). 개발 중 무료 키로는 합성 데이터만.
3. 원문을 덮어쓰지 않는다. 결과는 "제안"으로 보여주고 사용자가 적용.
4. 감정·건강·성격을 추정해 저장하지 않는다.
5. 실패해도 기록 기능은 정상 작동(AI는 부가 기능).

## 일일 제한
무료 3회, PLUS 30회. 테이블 `ai_usage(user_id, day, count, tokens_in, tokens_out, usd)`로 집계(service_role 전용). 초과 시 429 + 안내.

## 호출 (Deno)
```ts
const res = await fetch(
  `https://generativelanguage.googleapis.com/v1beta/models/${MODEL}:generateContent`,
  { method: 'POST',
    headers: { 'content-type': 'application/json', 'x-goog-api-key': Deno.env.get('GEMINI_KEY')! },
    body: JSON.stringify({
      systemInstruction: { parts: [{ text: SYSTEM[task] }] },
      contents: [{ role: 'user', parts: [{ text: input.slice(0, 6000) }] }],
      generationConfig: { maxOutputTokens: 512, temperature: 0.4 } }) });
const j = await res.json();
// j.usageMetadata.promptTokenCount / candidatesTokenCount 로 비용 기록
```
MODEL 기본 `gemini-2.5-flash-lite`. 모델 지원 종료 공지를 분기마다 확인하고 환경변수로 교체.

## 작업별 시스템 지시 (요지)
- polish: "사용자의 문장을 맞춤법·띄어쓰기·흐름만 고친다. 사실·감정·고유명사를 추가하지 않는다. 원문 길이 ±20%."
- next_question: "사용자가 쓴 장면에서 더 떠올릴 만한 감각 단서(장소·소리·사람)를 묻는 질문 2개. 평가·조언 금지."
- era_summary(batch): "주어진 공개 출처 요약만 근거로 200자 이내 중립 요약. 출처에 없는 내용 금지."

## 입력 최소화
페이지 본문만 보낸다. 닉네임·생일·사진·다른 페이지는 보내지 않는다. 로그에는 길이·토큰 수만, 본문 저장 금지.

## 비용 확인
월 비용 = 호출수 × (입력토큰×입력단가 + 출력토큰×출력단가). cost_model.py 의 AI 항목과 매월 비교.
