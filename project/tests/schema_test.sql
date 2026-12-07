-- LIFEVERSE schema 검증 스크립트 (로컬 Postgres 15+, Supabase 없이 실행)
-- 실행: psql -v ON_ERROR_STOP=1 -d <빈 DB> -f project/tests/schema_test.sql   (project/ 폴더 기준 경로 주의)
-- 실패 시 즉시 중단된다. 마지막 줄에 ALL TESTS PASSED 가 나와야 한다.

\set QUIET on
-- ---- Supabase 흉내 ---------------------------------------------------------
do $$ begin
  if not exists (select 1 from pg_roles where rolname='anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname='authenticated') then create role authenticated nologin; end if;
  if not exists (select 1 from pg_roles where rolname='service_role') then create role service_role nologin bypassrls; end if;
end $$;
create schema auth;
create table auth.users (id uuid primary key);
create function auth.uid() returns uuid language sql stable as
  $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
grant usage on schema auth to anon, authenticated;
grant execute on function auth.uid() to anon, authenticated;
grant usage on schema public to anon, authenticated, service_role;
alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;

\ir ../schema.sql
\ir ../../supabase/migrations/20261207120000_lifecycle_wall_slots.sql
\ir ../../supabase/migrations/20261207130000_era_published_metadata.sql

-- ---- 시드 (관리자 권한) ------------------------------------------------------
insert into auth.users values
 ('aaaaaaaa-0000-0000-0000-000000000001'),('bbbbbbbb-0000-0000-0000-000000000002'),
 ('cccccccc-0000-0000-0000-000000000003'),('dddddddd-0000-0000-0000-000000000004'),
 ('eeeeeeee-0000-0000-0000-000000000005');
insert into cities(country_code,name_ko,name_en,lat,lng) values
 ('KR','서울','Seoul',37.56,126.97),('JP','교토','Kyoto',35.01,135.76),
 ('FR','파리','Paris',48.85,2.35),('US','뉴욕','New York',40.71,-74.0);

-- T1 만 14세 미만 가입 차단
do $$ begin
  insert into profiles(id,nickname,country_code,birth_year,birth_month)
  values ('eeeeeeee-0000-0000-0000-000000000005','kid','KR', extract(year from now())::int - 10, 1);
  raise exception 'T1 FAIL';
exception when others then
  if sqlerrm like '%UNDER_14%' then raise notice 'T1 PASS under-14 blocked'; else raise; end if;
end $$;

insert into profiles(id,nickname,country_code,birth_year,birth_month) values
 ('aaaaaaaa-0000-0000-0000-000000000001','시아','KR',1985,5),
 ('bbbbbbbb-0000-0000-0000-000000000002','방문자B','JP',1990,3),
 ('cccccccc-0000-0000-0000-000000000003','방문자C','US',1995,7),
 ('dddddddd-0000-0000-0000-000000000004','유료D','KR',1980,1);
update profiles set plus_until = now() + interval '30 days' where nickname='유료D';

-- ---- A 로 전환 ---------------------------------------------------------------
set role authenticated;
select set_config('request.jwt.claim.sub','aaaaaaaa-0000-0000-0000-000000000001',false);

-- A: 10개 연도 × 10페이지 = 100페이지 (본문 50자 이상, 서로 다른 해시)
insert into pages(owner_id,year,title,body,content_hash,visibility)
select auth.uid(), 2000 + (g % 10), '장면 ' || g, repeat('기억의 문장입니다. ', 6), 'h' || g,
       case when g = 1 then 'public'::visibility when g = 2 then 'link'::visibility else 'private'::visibility end
from generate_series(1,99) g;

do $$ declare e record; begin
  select * into e from my_eligibility();
  if e.eligible or e.valid_pages <> 99 then raise exception 'T2 FAIL %', e; end if;
  raise notice 'T2 PASS 99 pages not eligible (years=%, pages=%)', e.distinct_years, e.valid_pages;
end $$;

-- 중복 페이지(같은 해시)는 세지 않음
insert into pages(owner_id,year,title,body,content_hash) values (auth.uid(),2001,'복제',repeat('x',60),'h5');
do $$ declare e record; begin
  select * into e from my_eligibility();
  if e.valid_pages <> 99 then raise exception 'T3 FAIL dup counted %', e; end if;
  raise notice 'T3 PASS duplicate page excluded';
end $$;

-- 짧은 글·사진 없음은 무효
insert into pages(owner_id,year,title,body,content_hash) values (auth.uid(),2002,'짧음','짧다','short1');
do $$ declare e record; begin
  select * into e from my_eligibility();
  if e.valid_pages <> 99 then raise exception 'T4 FAIL %', e; end if;
  raise notice 'T4 PASS short page without photo excluded';
end $$;

-- 사진을 붙이면 유효 → 100
insert into page_assets(page_id,owner_id,r2_key,mime,bytes,sha256)
select id, auth.uid(), 'u/a/1.webp','image/webp',200000,'s1' from pages where content_hash='short1';
do $$ declare e record; begin
  select * into e from my_eligibility();
  if not e.eligible then raise exception 'T5 FAIL %', e; end if;
  raise notice 'T5 PASS eligible at 100 pages / 10 years';
end $$;

-- 출생 이전 연도 차단
do $$ begin
  insert into pages(owner_id,year,title) values (auth.uid(),1970,'출생 전');
  raise exception 'T6 FAIL';
exception when others then
  if sqlerrm like '%OUT_OF_RANGE%' then raise notice 'T6 PASS pre-birth year blocked'; else raise; end if;
end $$;

-- 건축 + 위치 변경 2회 제한
select build_museum((select id from cities where name_en='Seoul'),'kr_modern') is not null as built \gset
do $$ declare left_ int; begin
  left_ := change_museum_location((select id from cities where name_en='Kyoto'), interval '0');
  if left_ <> 1 then raise exception 'T7 FAIL left=%', left_; end if;
  left_ := change_museum_location((select id from cities where name_en='Paris'), interval '0');
  if left_ <> 0 then raise exception 'T7 FAIL left=%', left_; end if;
  begin
    perform change_museum_location((select id from cities where name_en='New York'), interval '0');
    raise exception 'T7 FAIL third change allowed';
  exception when others then
    if sqlerrm not like '%LOCATION_CHANGE_LIMIT%' then raise; end if;
  end;
  raise notice 'T7 PASS location change limited to 2';
end $$;

-- 클라이언트가 위치 변경 횟수·PLUS 를 직접 수정 불가
do $$ begin
  update museums set location_changes = 0 where owner_id = auth.uid();
  raise exception 'T8 FAIL';
exception when insufficient_privilege then raise notice 'T8 PASS location_changes not client-writable';
end $$;
do $$ begin
  update profiles set plus_until = now() + interval '10 years' where id = auth.uid();
  raise exception 'T9 FAIL';
exception when insufficient_privilege then raise notice 'T9 PASS plus_until not client-writable';
end $$;

-- 무료 사용자 2층 증축 불가
do $$ begin
  insert into floors(museum_id,floor_index,purpose) select id,2,'works' from museums where owner_id=auth.uid();
  raise exception 'T10 FAIL';
exception when others then
  if sqlerrm like '%PLUS_REQUIRED%' then raise notice 'T10 PASS floor 2 needs PLUS'; else raise; end if;
end $$;

-- 1층 벽에 공개 페이지·링크 페이지·비공개 페이지 걸기
insert into wall_slots(floor_id,position,page_id)
select f.id, row_number() over (order by p.title), p.id
from floors f join museums m on m.id=f.museum_id, pages p
where m.owner_id=auth.uid() and f.floor_index=1 and p.owner_id=auth.uid() and p.title in ('장면 1','장면 2','장면 3');

-- 결제 권리 직접 지급 불가
do $$ begin
  insert into items(id,kind,name,license,status) values ('x','sticker','{}','own','published');
  raise exception 'T11a FAIL';
exception when insufficient_privilege or others then
  if sqlerrm like 'T11a%' then raise; end if; raise notice 'T11a PASS client cannot create items';
end $$;

-- ---- B 로 전환 ---------------------------------------------------------------
select set_config('request.jwt.claim.sub','bbbbbbbb-0000-0000-0000-000000000002',false);

do $$ declare n int; begin
  select count(*) into n from pages where owner_id='aaaaaaaa-0000-0000-0000-000000000001';
  if n <> 1 then raise exception 'T12 FAIL B sees % pages of A (expected only 1 public)', n; end if;
  select count(*) into n from profiles where id='aaaaaaaa-0000-0000-0000-000000000001';
  if n <> 0 then raise exception 'T12 FAIL B reads A profile row (birth data)'; end if;
  select count(*) into n from public_profiles where id='aaaaaaaa-0000-0000-0000-000000000001';
  if n <> 1 then raise exception 'T12 FAIL public profile missing'; end if;
  select count(*) into n from floors;
  if n <> 0 then raise exception 'T12 FAIL private floor visible'; end if;
  raise notice 'T12 PASS B sees only public page, no profile row, no private floor';
end $$;

do $$ begin
  update pages set title='hacked' where owner_id='aaaaaaaa-0000-0000-0000-000000000001';
  if exists (select 1 from pages where title='hacked') then raise exception 'T13 FAIL'; end if;
  raise notice 'T13 PASS B cannot edit A pages';
end $$;

do $$ begin
  insert into entitlements(user_id,item_id) values (auth.uid(),'sticker.free_01');
  raise exception 'T14 FAIL';
exception when others then
  if sqlerrm like 'T14%' then raise; end if; raise notice 'T14 PASS client cannot self-grant entitlement';
end $$;

-- ---- A: 박물관·1층을 공개, 정원 1명 -------------------------------------------
select set_config('request.jwt.claim.sub','aaaaaaaa-0000-0000-0000-000000000001',false);
update museums set visibility='public' where owner_id=auth.uid();
update floors set visibility='public', capacity=1
 where museum_id=(select id from museums where owner_id=auth.uid());

select set_config('request.jwt.claim.sub','bbbbbbbb-0000-0000-0000-000000000002',false);
do $$ declare n int; begin
  select count(*) into n from floors;
  if n <> 1 then raise exception 'T15 FAIL public floor not visible'; end if;
  -- 벽에 걸린 3장 중 private(장면 3)은 여전히 안 보이고 link(장면 2)는 보임
  select count(*) into n from pages p join wall_slots s on s.page_id=p.id;
  if n <> 2 then raise exception 'T15 FAIL exhibited visible pages=% (expected 2)', n; end if;
  raise notice 'T15 PASS public floor visible, private page on wall stays hidden';
end $$;

insert into reservations(floor_id,visitor_id,slot_start)
select id, auth.uid(), '2027-01-01 10:00+09' from floors;

select set_config('request.jwt.claim.sub','cccccccc-0000-0000-0000-000000000003',false);
do $$ begin
  insert into reservations(floor_id,visitor_id,slot_start)
  select id, auth.uid(), '2027-01-01 10:00+09' from floors;
  raise exception 'T16 FAIL';
exception when others then
  if sqlerrm like '%SLOT_FULL%' then raise notice 'T16 PASS capacity enforced'; else raise; end if;
end $$;

-- 익명 방문자
reset role;
set role anon;
select set_config('request.jwt.claim.sub','',false);
do $$ declare n int; begin
  select count(*) into n from floors;
  if n <> 1 then raise exception 'T17 FAIL anon floors=%', n; end if;
  select count(*) into n from pages;
  if n <> 2 then raise exception 'T17 FAIL anon pages=% (expected public+exhibited link)', n; end if;
  raise notice 'T17 PASS anonymous visitor sees public floor only';
end $$;

-- ---- 화폐 3종 (동전·지폐·수표) -------------------------------------------------
reset role;
insert into items(id,kind,name,price_coin,price_bill,license,status) values
 ('sticker.star_01','sticker','{"ko":"별"}',20,null,'own','published'),
 ('sticker.gold_01','sticker','{"ko":"금박"}',null,30,'own','published'),
 ('furniture.sofa_01','furniture','{"ko":"소파"}',60,50,'own','published');
insert into vouchers(code,title,benefit,starts_at,expires_at,max_redemptions,status) values
 ('WELCOME100','환영 수표','{"coin":100}', now(), now()+interval '30 days', null,'published'),
 ('OLD','지난 이벤트','{"coin":999}', now()-interval '10 days', now()-interval '1 day', null,'published');

do $$ begin
  if (select balance from wallets w join profiles p on p.id=w.user_id where p.nickname='시아' and currency='coin') <> 300 then
    raise exception 'T23 FAIL museum build reward missing'; end if;
  raise notice 'T23 PASS first museum grants 300 coins once';
end $$;

set role authenticated;
select set_config('request.jwt.claim.sub','bbbbbbbb-0000-0000-0000-000000000002',false);
insert into pages(owner_id,year,title,body,content_hash)
select auth.uid(), 2000+g, 'B장면'||g, repeat('동전 테스트 문장입니다. ',5), 'b'||g from generate_series(1,7) g;

do $$ declare got int; total int := 0; r record; begin
  for r in select id from pages where owner_id=auth.uid() order by title loop
    total := total + claim_page_coins(r.id);
  end loop;
  if total <> 50 then raise exception 'T24 FAIL daily cap total=%', total; end if;
  got := claim_page_coins((select id from pages where owner_id=auth.uid() order by title limit 1));
  if got <> 0 then raise exception 'T24 FAIL double claim'; end if;
  raise notice 'T24 PASS page coins: 10 each, daily cap 50, no double claim';
end $$;

do $$ begin
  update wallets set balance = 999999 where user_id = auth.uid();
  if (select balance from wallets where user_id=auth.uid() and currency='coin') = 999999 then raise exception 'T25 FAIL'; end if;
  raise notice 'T25 PASS client cannot edit wallet (RLS: 0 rows)';
exception when insufficient_privilege then raise notice 'T25 PASS client cannot edit wallet';
end $$;
do $$ begin
  insert into wallet_ledger(user_id,currency,delta,reason,idempotency_key) values (auth.uid(),'bill',10000,'admin_adjust','x');
  raise exception 'T26 FAIL';
exception when others then if sqlerrm like 'T26%' then raise; end if; raise notice 'T26 PASS client cannot mint currency';
end $$;
do $$ begin
  perform credit_bills(gen_random_uuid(), 100);
  raise exception 'T27 FAIL';
exception when insufficient_privilege then raise notice 'T27 PASS client cannot call credit_bills';
end $$;

do $$ begin
  perform buy_item('sticker.star_01','coin');
  if (select balance from wallets where user_id=auth.uid() and currency='coin') <> 30 then raise exception 'T28 FAIL balance'; end if;
  begin perform buy_item('sticker.gold_01','coin'); raise exception 'T28 FAIL bill-only via coin';
  exception when others then if sqlerrm not like 'NOT_SOLD_FOR_COIN%' then raise; end if; end;
  begin perform buy_item('furniture.sofa_01','coin'); raise exception 'T28 FAIL overdraft';
  exception when others then if sqlerrm not like '%INSUFFICIENT_BALANCE%' then raise; end if; end;
  if exists (select 1 from entitlements where user_id=auth.uid() and item_id='furniture.sofa_01') then raise exception 'T28 FAIL rollback'; end if;
  raise notice 'T28 PASS coin purchase, bill-only item blocked for coins, overdraft rolled back';
end $$;

do $$ declare b jsonb; begin
  b := redeem_voucher('WELCOME100');
  if (select balance from wallets where user_id=auth.uid() and currency='coin') <> 130 then raise exception 'T29 FAIL'; end if;
  begin perform redeem_voucher('WELCOME100'); raise exception 'T29 FAIL reuse';
  exception when others then if sqlerrm not like '%ALREADY_USED%' then raise; end if; end;
  begin perform redeem_voucher('OLD'); raise exception 'T29 FAIL expired';
  exception when others then if sqlerrm not like '%EXPIRED%' then raise; end if; end;
  raise notice 'T29 PASS voucher once, expired voucher rejected';
end $$;

-- 결제 서버(관리자 권한)가 지폐 두 묶음 충전
reset role;
insert into purchases(id,user_id,provider,provider_tx_id,product,amount,currency,state) values
 ('11111111-0000-0000-0000-000000000001','bbbbbbbb-0000-0000-0000-000000000002','sandbox','tx1','bills_100',1100,'KRW','paid'),
 ('11111111-0000-0000-0000-000000000002','bbbbbbbb-0000-0000-0000-000000000002','sandbox','tx2','bills_100',1100,'KRW','paid');
select credit_bills('11111111-0000-0000-0000-000000000001',100);
select credit_bills('11111111-0000-0000-0000-000000000001',100);   -- 중복 웹훅
select credit_bills('11111111-0000-0000-0000-000000000002',100);
do $$ begin
  if (select balance from wallets where user_id='bbbbbbbb-0000-0000-0000-000000000002' and currency='bill') <> 200 then
    raise exception 'T30 FAIL duplicate credit'; end if;
  raise notice 'T30 PASS bills credited once per purchase';
end $$;

set role authenticated;
select set_config('request.jwt.claim.sub','bbbbbbbb-0000-0000-0000-000000000002',false);
select buy_item('sticker.gold_01','bill');
reset role;
do $$ declare r int; begin
  begin perform refund_bills('11111111-0000-0000-0000-000000000001'); raise exception 'T31 FAIL used lot refunded';
  exception when others then if sqlerrm not like '%ALREADY_USED%' then raise; end if; end;
  r := refund_bills('11111111-0000-0000-0000-000000000002');
  if r <> 100 or (select balance from wallets where user_id='bbbbbbbb-0000-0000-0000-000000000002' and currency='bill') <> 70 then
    raise exception 'T31 FAIL refund amount'; end if;
  raise notice 'T31 PASS FIFO spend: used lot not refundable, untouched lot refunded within 7 days';
end $$;

-- ---- 휴면·삭제 수명주기 (관리자 권한으로 시간 조작) ---------------------------------
reset role;
update profiles set last_seen_at = now() - interval '13 months'
 where nickname in ('시아','유료D','방문자C');

do $$ declare r record; begin
  select * into r from run_lifecycle(now());
  if r.dormant <> 2 or r.noticed <> 2 then raise exception 'T18 FAIL %', r; end if;
  if (select state from profiles where nickname='유료D') <> 'active' then raise exception 'T18 FAIL paid user touched'; end if;
  raise notice 'T18 PASS dormant+notice for free users, PLUS user exempt';
end $$;

-- 휴면 중이면 공개 박물관이 안 보여야 함
set role anon;
do $$ begin
  if exists (select 1 from floors) then raise exception 'T19 FAIL dormant museum visible'; end if;
  raise notice 'T19 PASS dormant museum hidden';
end $$;
reset role;

-- C 는 로그인해서 복귀
set role authenticated;
select set_config('request.jwt.claim.sub','cccccccc-0000-0000-0000-000000000003',false);
select touch_seen();
reset role;

do $$ declare r record; begin
  select * into r from run_lifecycle(now() + interval '24 days');
  if r.final_noticed <> 1 or r.deleted <> 0 then raise exception 'T20 FAIL %', r; end if;
  select * into r from run_lifecycle(now() + interval '31 days');
  if r.deleted <> 1 then raise exception 'T20 FAIL delete %', r; end if;
  if exists (select 1 from profiles where nickname='시아') then raise exception 'T20 FAIL profile remains'; end if;
  if exists (select 1 from pages where owner_id='aaaaaaaa-0000-0000-0000-000000000001') then raise exception 'T20 FAIL pages remain'; end if;
  if not exists (select 1 from outbox where kind='r2_delete_prefix') then raise exception 'T20 FAIL no r2 job'; end if;
  if (select state from profiles where nickname='방문자C') <> 'active' then raise exception 'T20 FAIL reactivated user'; end if;
  if (select state from profiles where nickname='유료D') <> 'active' then raise exception 'T20 FAIL lapsed PLUS counted from last login instead of expiry'; end if;
  raise notice 'T20 PASS final notice, deletion after 30 days, R2 job queued, returning user kept';
end $$;

-- 클라이언트는 수명주기 함수를 실행할 수 없음
set role authenticated;
do $$ begin
  perform run_lifecycle(now());
  raise exception 'T21 FAIL';
exception when insufficient_privilege then raise notice 'T21 PASS run_lifecycle not callable by clients';
end $$;
do $$ begin
  perform eligibility('dddddddd-0000-0000-0000-000000000004');
  raise exception 'T22 FAIL';
exception when insufficient_privilege then raise notice 'T22 PASS other user eligibility hidden';
end $$;
reset role;

-- QA gate 7: reject incomplete published metadata and keep valid cards visible.
reset role;
do $$
declare fixture record;
begin
  for fixture in
    select * from (values
      (null::text, 'own'),
      ('https://example.invalid/source', null::text),
      ('', ''),
      (E' \t\n', 'own'),
      ('https://example.invalid/source', E' \t\n')
    ) as cases(source_url, license)
  loop
    begin
      insert into era_items (country_code, year, category, title, summary, status, source_url, license)
      values ('KR', 2020, 'qa', 'QA7 incomplete', 'Synthetic fixture', 'published', fixture.source_url, fixture.license);
      raise exception 'QA7 FAIL: incomplete metadata accepted';
    exception when check_violation then
      if sqlerrm not like '%era_published_needs_source%' then raise; end if;
    end;
  end loop;

  insert into era_items (country_code, year, category, title, summary, status, source_url, license)
  values ('KR', 2020, 'qa', 'QA7 valid', 'Synthetic fixture', 'published', 'https://example.invalid/source', 'own');
end $$;

set role anon;
do $$ begin
  if exists (select 1 from era_items where title = 'QA7 incomplete')
     or (select count(*) from era_items where title = 'QA7 valid') <> 1 then
    raise exception 'QA7 FAIL: anonymous visibility mismatch';
  end if;
  raise notice 'QA7 PASS: blank and whitespace blocked; valid card visible to anon';
end $$;
reset role;

\echo ALL TESTS PASSED
