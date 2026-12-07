"""LIFEVERSE 월 운영비 계산기 (표준 라이브러리만 사용).

실행: python project/cost_model.py
가정값을 바꾸려면 SCENARIOS 의 숫자만 고치면 된다.
요금 단가는 2026-12-07 확인 기준이며 출처는 project/COST_MODEL.md 에 있다.
"""

KRW_PER_USD = 1350  # 2026-12 초 시장환율 약 1,325~1,335원 + 여유분

# ---- 공식 요금 단가 (USD) -------------------------------------------------
SUPABASE_PRO_BASE = 25.0          # 월
SUPABASE_COMPUTE = {"micro": 10, "small": 15, "medium": 60, "large": 110}
SUPABASE_COMPUTE_CREDIT = 10.0
SUPABASE_DB_INCLUDED_GB = 8;   SUPABASE_DB_PER_GB = 0.125
SUPABASE_EGRESS_INCLUDED_GB = 250; SUPABASE_EGRESS_PER_GB = 0.09
SUPABASE_MAU_INCLUDED = 100_000;   SUPABASE_PER_MAU = 0.00325
SUPABASE_RT_CONN_INCLUDED = 500;   SUPABASE_RT_PER_1000_CONN = 10.0
SUPABASE_RT_MSG_INCLUDED_M = 5;    SUPABASE_RT_PER_M_MSG = 2.50
SUPABASE_FN_INCLUDED_M = 2;        SUPABASE_FN_PER_M = 2.0

R2_PER_GB = 0.015; R2_FREE_GB = 10
R2_CLASS_A_PER_M = 4.50; R2_CLASS_A_FREE_M = 1
R2_CLASS_B_PER_M = 0.36; R2_CLASS_B_FREE_M = 10

CF_WORKERS_PAID = 5.0  # 선택

# Gemini (paid tier, 데이터 학습 미사용) per 1M tokens
GEMINI = {
    "2.5-flash-lite": (0.10, 0.40),
    "3.1-flash-lite": (0.25, 1.50),
}
SES_PER_1000 = 0.16  # 2026-07 이후 신규 계정 기본 Essentials 가정(보수적)

APPLE_DEV_PER_YEAR = 99.0
DOMAIN_PER_YEAR = 15.0

DAYS = 30


def scenario_cost(s):
    out = {}
    # --- Supabase -----------------------------------------------------------
    compute = max(SUPABASE_COMPUTE[s["compute"]] - SUPABASE_COMPUTE_CREDIT, 0)
    db_gb = s["registered"] * s["db_mb_per_user"] / 1024
    db_over = max(db_gb - SUPABASE_DB_INCLUDED_GB, 0) * SUPABASE_DB_PER_GB
    egress_gb = s["dau"] * s["api_mb_per_dau_day"] * DAYS / 1024
    egress_over = max(egress_gb - SUPABASE_EGRESS_INCLUDED_GB, 0) * SUPABASE_EGRESS_PER_GB
    mau_over = max(s["mau"] - SUPABASE_MAU_INCLUDED, 0) * SUPABASE_PER_MAU
    rt_conn_over = max(s["rt_peak_conn"] - SUPABASE_RT_CONN_INCLUDED, 0) / 1000 * SUPABASE_RT_PER_1000_CONN
    rt_msg_over = max(s["rt_msgs_m"] - SUPABASE_RT_MSG_INCLUDED_M, 0) * SUPABASE_RT_PER_M_MSG
    fn_m = s["dau"] * s["fn_calls_per_dau_day"] * DAYS / 1e6
    fn_over = max(fn_m - SUPABASE_FN_INCLUDED_M, 0) * SUPABASE_FN_PER_M
    out["Supabase Pro 기본료"] = SUPABASE_PRO_BASE
    out[f"Supabase 컴퓨트({s['compute']}) - 크레딧"] = compute
    out[f"DB 용량 초과 (총 {db_gb:,.1f}GB)"] = db_over
    out[f"API 전송 초과 (총 {egress_gb:,.0f}GB)"] = egress_over
    out["MAU 초과"] = mau_over
    out[f"실시간 동시접속 초과 (피크 {s['rt_peak_conn']:,})"] = rt_conn_over
    out[f"실시간 메시지 초과 ({s['rt_msgs_m']}M건)"] = rt_msg_over
    out[f"Edge Function 초과 ({fn_m:,.1f}M회)"] = fn_over

    # --- 사진 저장 (Cloudflare R2, 전송료 0) ----------------------------------
    photo_gb = s["registered"] * s["photos_per_user"] * s["mb_per_photo"] / 1024
    out[f"R2 사진 저장 (총 {photo_gb:,.0f}GB)"] = max(photo_gb - R2_FREE_GB, 0) * R2_PER_GB
    writes_m = s["dau"] * s["uploads_per_dau_day"] * 2 * DAYS / 1e6  # 본문+썸네일
    reads_m = s["dau"] * s["image_views_per_dau_day"] * (1 - s["cdn_hit"]) * DAYS / 1e6
    out["R2 쓰기 요청"] = max(writes_m - R2_CLASS_A_FREE_M, 0) * R2_CLASS_A_PER_M
    out["R2 읽기 요청 (CDN 캐시 제외)"] = max(reads_m - R2_CLASS_B_FREE_M, 0) * R2_CLASS_B_PER_M

    # --- AI ------------------------------------------------------------------
    pin, pout = GEMINI[s["ai_model"]]
    calls = s["dau"] * s["ai_user_share"] * s["ai_calls_per_user_day"] * DAYS
    ai = calls * (s["ai_in_tok"] * pin + s["ai_out_tok"] * pout) / 1e6
    out[f"AI 호출 ({s['ai_model']}, 월 {calls:,.0f}회)"] = ai
    out["시대 추억 자료 사전 생성(월 환산)"] = s["era_pregen_usd_per_month"]

    # --- 기타 -----------------------------------------------------------------
    out[f"이메일 (월 {s['emails']:,}통)"] = s["emails"] / 1000 * SES_PER_1000
    out["Cloudflare Workers Paid"] = CF_WORKERS_PAID if s["workers_paid"] else 0
    out["Apple 개발자(연 $99 월할)"] = APPLE_DEV_PER_YEAR / 12
    out["도메인(월할)"] = DOMAIN_PER_YEAR / 12
    return out


COMMON = dict(registered=100_000, dau=10_000, mau=35_000, emails=12_000)

SCENARIOS = {
    "A_최소(린)": dict(COMMON,
        compute="small", db_mb_per_user=0.08, api_mb_per_dau_day=0.6,
        rt_peak_conn=400, rt_msgs_m=3, fn_calls_per_dau_day=3,
        photos_per_user=25, mb_per_photo=0.30, uploads_per_dau_day=0.5,
        image_views_per_dau_day=60, cdn_hit=0.90,
        ai_model="2.5-flash-lite", ai_user_share=0.0, ai_calls_per_user_day=0,
        ai_in_tok=0, ai_out_tok=0, era_pregen_usd_per_month=1,
        workers_paid=False),
    "B_권장(안전)": dict(COMMON,
        compute="medium", db_mb_per_user=0.15, api_mb_per_dau_day=1.5,
        rt_peak_conn=1500, rt_msgs_m=15, fn_calls_per_dau_day=8,
        photos_per_user=60, mb_per_photo=0.40, uploads_per_dau_day=1.0,
        image_views_per_dau_day=80, cdn_hit=0.80,
        ai_model="2.5-flash-lite", ai_user_share=0.2, ai_calls_per_user_day=3,
        ai_in_tok=1500, ai_out_tok=400, era_pregen_usd_per_month=3,
        workers_paid=True),
    "C_여유(원본보관+AI확대)": dict(COMMON,
        compute="large", db_mb_per_user=0.3, api_mb_per_dau_day=3,
        rt_peak_conn=5000, rt_msgs_m=60, fn_calls_per_dau_day=15,
        photos_per_user=80, mb_per_photo=2.5, uploads_per_dau_day=2.0,
        image_views_per_dau_day=120, cdn_hit=0.70,
        ai_model="3.1-flash-lite", ai_user_share=0.4, ai_calls_per_user_day=5,
        ai_in_tok=2500, ai_out_tok=600, era_pregen_usd_per_month=10,
        workers_paid=True),
}


def main():
    print(f"환율 가정: 1 USD = {KRW_PER_USD:,}원 | 가입 10만, DAU 1만, MAU 3.5만\n")
    for name, s in SCENARIOS.items():
        items = scenario_cost(s)
        total = sum(items.values())
        print(f"== {name} ==")
        for k, v in items.items():
            if v >= 0.005:
                print(f"  {k:<42} ${v:>9,.2f}  ({v*KRW_PER_USD:>10,.0f}원)")
        print(f"  {'합계/월':<42} ${total:>9,.2f}  ({total*KRW_PER_USD:>10,.0f}원)")
        print(f"  {'합계/년':<42} ${total*12:>9,.2f}  ({total*12*KRW_PER_USD:>10,.0f}원)\n")
    print("1회성: Google Play 등록 $25, 문화자산·법률 검토 등 외주비 제외")


if __name__ == "__main__":
    main()
