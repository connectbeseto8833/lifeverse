-- LIFEVERSE schema v0.3 (Supabase / PostgreSQL 15+)
-- 전제: Supabase 프로젝트(auth.users, auth.uid(), anon/authenticated/service_role 역할 존재)
-- 검증: project/tests/schema_test.sql 로 로컬 Postgres 16 에서 실행 확인
-- 원칙: 기본 비공개, 서버(RLS·함수)가 최종 판단, 결제·권리 지급은 service_role 만

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- 타입
-- ---------------------------------------------------------------------------
create type visibility     as enum ('private','invite','link','public');
create type date_precision as enum ('year','month','day','unknown');
create type account_state  as enum ('active','dormant','deletion_notice','deleted');
create type review_state   as enum ('draft','review','published','retired');

-- ---------------------------------------------------------------------------
-- 사용자
-- ---------------------------------------------------------------------------
create table public.profiles (
  id            uuid primary key references auth.users(id) on delete cascade,
  nickname      text not null check (char_length(nickname) between 2 and 20),
  country_code  char(2) not null check (country_code ~ '^[A-Z]{2}$'),
  birth_year    int  not null check (birth_year between 1900 and 2100),
  birth_month   int  not null check (birth_month between 1 and 12),
  birth_day     int  check (birth_day between 1 and 31),          -- 선택, 소유자만 조회
  locale        text not null default 'ko',
  bio           text check (char_length(bio) <= 80),
  state         account_state not null default 'active',
  last_seen_at  timestamptz not null default now(),
  plus_until    timestamptz,                                       -- 유료(PLUS) 만료 시각
  archive_keep  boolean not null default false,                    -- 보관권 보유 시 휴면 삭제 제외
  created_at    timestamptz not null default now()
);

-- 만 14세 미만 가입 차단 (연·월 기준, 일 미입력 시 보수적으로 말일 가정)
create or replace function public.age_years(p_year int, p_month int, ref date default current_date)
returns int language sql immutable as $$
  select extract(year from age(ref, make_date(p_year, p_month, 1) + interval '1 month' - interval '1 day'))::int
$$;

create or replace function public.check_profile_age() returns trigger language plpgsql as $$
begin
  if public.age_years(new.birth_year, new.birth_month) < 14 then
    raise exception 'UNDER_14_NOT_ALLOWED';
  end if;
  return new;
end $$;
create trigger profiles_age before insert on public.profiles
  for each row execute function public.check_profile_age();

create or replace function public.is_plus(uid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select plus_until > now() from profiles where id = uid), false)
$$;

create table public.consents (
  id          bigint generated always as identity primary key,
  user_id     uuid not null references public.profiles(id) on delete cascade,
  purpose     text not null,            -- terms, privacy, marketing, public_search, research
  version     text not null,
  granted_at  timestamptz not null default now(),
  revoked_at  timestamptz
);

-- ---------------------------------------------------------------------------
-- 다이어리 페이지
-- ---------------------------------------------------------------------------
create table public.pages (
  id            uuid primary key default gen_random_uuid(),
  owner_id      uuid not null references public.profiles(id) on delete cascade,
  year          int,                                  -- null 이면 연도 미확정 보관함
  month         int check (month between 1 and 12),
  day           int check (day between 1 and 31),
  precision     date_precision not null default 'year',
  title         text not null default '' check (char_length(title) <= 80),
  body          text not null default '' check (char_length(body) <= 5000),
  place         text check (char_length(place) <= 80),   -- 도시 수준까지만
  tags          text[] not null default '{}',
  visibility    visibility not null default 'private',
  share_token   text unique,                          -- visibility=link 일 때 사용
  layout        jsonb not null default '{"v":1,"w":1080,"h":1440,"objects":[]}',
  content_hash  text,                                 -- 중복 판정용 (클라이언트 계산 + 서버 재계산 권장)
  revision      int not null default 1,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  deleted_at    timestamptz
);
create index pages_owner_year on public.pages(owner_id, year) where deleted_at is null;

create or replace function public.check_page() returns trigger language plpgsql as $$
declare b_year int;
begin
  select birth_year into b_year from public.profiles where id = new.owner_id;
  if new.year is not null and (new.year < b_year or new.year > extract(year from now())::int) then
    raise exception 'PAGE_YEAR_OUT_OF_RANGE';
  end if;
  if new.year is null and new.precision <> 'unknown' then
    new.precision := 'unknown';
  end if;
  if tg_op = 'UPDATE' then
    new.revision := old.revision + 1;
    new.updated_at := now();
  end if;
  return new;
end $$;
create trigger pages_check before insert or update on public.pages
  for each row execute function public.check_page();

create table public.page_assets (
  id          uuid primary key default gen_random_uuid(),
  page_id     uuid not null references public.pages(id) on delete cascade,
  owner_id    uuid not null references public.profiles(id) on delete cascade,
  r2_key      text not null unique,                   -- u/{owner_id}/{asset_id}.webp
  thumb_key   text,
  mime        text not null check (mime in ('image/webp','image/jpeg','image/png','image/avif')),
  bytes       int  not null check (bytes between 1 and 15000000),
  width       int, height int,
  sha256      text not null,
  created_at  timestamptz not null default now()
);
create index page_assets_page on public.page_assets(page_id);

create table public.page_links (
  id        bigint generated always as identity primary key,
  page_id   uuid not null references public.pages(id) on delete cascade,
  owner_id  uuid not null references public.profiles(id) on delete cascade,
  url       text not null check (url ~ '^https?://'),
  title     text,
  position  int not null default 0
);

-- 건축 자격: 서로 다른 확정 연도 10개 + 유효 페이지 100개
create or replace function public.eligibility(uid uuid)
returns table(distinct_years int, valid_pages int, eligible boolean)
language sql stable security definer set search_path = public as $$
  with valid as (
    select distinct on (coalesce(p.content_hash, p.id::text)) p.id, p.year
    from pages p
    where p.owner_id = uid
      and p.deleted_at is null
      and p.year is not null and p.precision <> 'unknown'
      and btrim(p.title) <> ''
      and ( char_length(p.body) >= 50
            or exists (select 1 from page_assets a where a.page_id = p.id) )
  )
  select count(distinct year)::int, count(*)::int,
         (count(distinct year) >= 10 and count(*) >= 100)
  from valid
$$;

-- ---------------------------------------------------------------------------
-- 회상 콘텐츠
-- ---------------------------------------------------------------------------
create table public.prompts (
  id        bigint generated always as identity primary key,
  stage     text not null,          -- infant, elementary, teen, young_adult, 30s, 40s ...
  locale    text not null,
  text      text not null,
  next_ids  bigint[] not null default '{}',
  version   int not null default 1,
  status    review_state not null default 'draft'
);

create table public.prompt_responses (
  user_id    uuid not null references public.profiles(id) on delete cascade,
  prompt_id  bigint not null references public.prompts(id),
  response   text not null check (response in ('answered','skipped','unknown','not_applicable','declined')),
  page_id    uuid references public.pages(id) on delete set null,
  at         timestamptz not null default now(),
  primary key (user_id, prompt_id)
);

create table public.era_items (
  id             bigint generated always as identity primary key,
  country_code   char(2) not null,
  year           int not null,
  category       text not null,   -- society, pop_culture, tech, sports, food, school, game ...
  locale         text not null default 'ko',
  title          text not null,
  summary        text not null check (char_length(summary) <= 200),  -- 자체 작성 요약만
  source_url     text,
  license        text,            -- 예: CC BY-SA 4.0 (Wikipedia), CC0 (Wikidata), own
  image_url      text,
  image_license  text,
  status         review_state not null default 'draft',
  suggested_by   uuid references public.profiles(id) on delete set null,
  reviewed_by    uuid,
  created_at     timestamptz not null default now(),
  constraint era_published_needs_source check (
    status <> 'published' or (source_url is not null and license is not null)),
  constraint era_image_needs_license check (image_url is null or image_license is not null)
);
create index era_lookup on public.era_items(country_code, year, locale) where status = 'published';

-- ---------------------------------------------------------------------------
-- 박물관
-- ---------------------------------------------------------------------------
create table public.cities (
  id            bigint generated always as identity primary key,
  country_code  char(2) not null,
  name_ko       text not null,
  name_en       text not null,
  lat           double precision not null,
  lng           double precision not null
);

create table public.museums (
  id                uuid primary key default gen_random_uuid(),
  owner_id          uuid not null unique references public.profiles(id) on delete cascade,
  city_id           bigint not null references public.cities(id),
  style_id          text not null,
  location_changes  int not null default 0 check (location_changes between 0 and 2),
  last_moved_at     timestamptz,
  visibility        visibility not null default 'private',
  built_at          timestamptz not null default now()
);

create table public.museum_location_history (
  id         bigint generated always as identity primary key,
  museum_id  uuid not null references public.museums(id) on delete cascade,
  from_city  bigint references public.cities(id),
  to_city    bigint not null references public.cities(id),
  changed_at timestamptz not null default now()
);

create or replace function public.build_museum(p_city bigint, p_style text)
returns uuid language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); e record; mid uuid;
begin
  if uid is null then raise exception 'AUTH_REQUIRED'; end if;
  select * into e from eligibility(uid);
  if not e.eligible then
    raise exception 'NOT_ELIGIBLE years=% pages=%', e.distinct_years, e.valid_pages;
  end if;
  insert into museums(owner_id, city_id, style_id) values (uid, p_city, p_style) returning id into mid;
  insert into museum_location_history(museum_id, from_city, to_city) values (mid, null, p_city);
  insert into floors(museum_id, floor_index, purpose, title) values (mid, 1, 'life', '인생 전시관');
  perform _earn_coins(uid, 'earn_museum', uid::text);       -- 첫 완공 보상 (1회)
  return mid;
end $$;

create or replace function public.change_museum_location(p_city bigint, p_cooldown interval default '30 days')
returns int language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); m museums;
begin
  select * into m from museums where owner_id = uid for update;
  if not found then raise exception 'NO_MUSEUM'; end if;
  if m.location_changes >= 2 then raise exception 'LOCATION_CHANGE_LIMIT'; end if;
  if m.last_moved_at is not null and m.last_moved_at > now() - p_cooldown then
    raise exception 'LOCATION_CHANGE_COOLDOWN';
  end if;
  if m.city_id = p_city then raise exception 'SAME_CITY'; end if;
  update museums set city_id = p_city, location_changes = location_changes + 1, last_moved_at = now()
   where id = m.id;
  insert into museum_location_history(museum_id, from_city, to_city) values (m.id, m.city_id, p_city);
  return 2 - (m.location_changes + 1);   -- 남은 변경 횟수
end $$;

create table public.floors (
  id           uuid primary key default gen_random_uuid(),
  museum_id    uuid not null references public.museums(id) on delete cascade,
  floor_index  int not null check (floor_index between 1 and 10),
  purpose      text not null default 'life',  -- life, works, major, special, fan
  title        text not null default '',
  visibility   visibility not null default 'private',
  capacity     int check (capacity between 1 and 500),   -- 동시 입장/슬롯당 정원
  unique (museum_id, floor_index)
);

create or replace function public.check_floor_plus() returns trigger language plpgsql
security definer set search_path = public as $$
declare uid uuid;
begin
  select owner_id into uid from museums where id = new.museum_id;
  if new.floor_index > 1 and not is_plus(uid) then raise exception 'PLUS_REQUIRED_FOR_FLOORS'; end if;
  return new;
end $$;
create trigger floors_plus before insert on public.floors
  for each row execute function public.check_floor_plus();

create table public.wall_slots (
  id        bigint generated always as identity primary key,
  floor_id  uuid not null references public.floors(id) on delete cascade,
  room      int not null default 1,
  position  int not null,
  page_id   uuid references public.pages(id) on delete set null,
  unique (floor_id, room, position)
);

create table public.access_grants (
  id          bigint generated always as identity primary key,
  floor_id    uuid not null references public.floors(id) on delete cascade,
  grantee_id  uuid not null references public.profiles(id) on delete cascade,
  role        text not null default 'visitor' check (role in ('visitor','editor')),
  expires_at  timestamptz,
  revoked_at  timestamptz,
  unique (floor_id, grantee_id)
);

-- 열람 판단: 기본 거부, 박물관과 층 중 더 좁은 범위 우선, 휴면 이후 상태면 비공개
create or replace function public.vis_rank(v visibility) returns int language sql immutable as $$
  select case v when 'private' then 0 when 'invite' then 1 when 'link' then 2 else 3 end
$$;

create or replace function public.can_view_floor(f_id uuid, viewer uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1
    from floors f join museums m on m.id = f.museum_id join profiles o on o.id = m.owner_id
    where f.id = f_id and (
      m.owner_id = viewer
      or ( o.state = 'active' and (
            (least(vis_rank(m.visibility), vis_rank(f.visibility)) = 3)
         or (least(vis_rank(m.visibility), vis_rank(f.visibility)) >= 1
             and exists (select 1 from access_grants g
                         where g.floor_id = f.id and g.grantee_id = viewer
                           and g.revoked_at is null
                           and (g.expires_at is null or g.expires_at > now())))))
    )
  )
$$;

create table public.reservations (
  id          bigint generated always as identity primary key,
  floor_id    uuid not null references public.floors(id) on delete cascade,
  visitor_id  uuid not null references public.profiles(id) on delete cascade,
  slot_start  timestamptz not null,
  created_at  timestamptz not null default now(),
  unique (floor_id, visitor_id, slot_start)
);

create or replace function public.check_reservation() returns trigger language plpgsql
security definer set search_path = public as $$
declare cap int; n int;
begin
  if not can_view_floor(new.floor_id, new.visitor_id) then raise exception 'NO_ACCESS'; end if;
  select capacity into cap from floors where id = new.floor_id for update;
  if cap is not null then
    select count(*) into n from reservations where floor_id = new.floor_id and slot_start = new.slot_start;
    if n >= cap then raise exception 'SLOT_FULL'; end if;
  end if;
  return new;
end $$;
create trigger reservations_cap before insert on public.reservations
  for each row execute function public.check_reservation();

-- ---------------------------------------------------------------------------
-- 상점·결제 (쓰기는 service_role 전용: 결제 검증 Edge Function)
-- ---------------------------------------------------------------------------
create table public.items (
  id          text primary key,     -- sticker.flower_01
  kind        text not null check (kind in ('sticker','frame','tape','font','background','furniture','facade','light','floor_material')),
  name        jsonb not null,       -- {"ko":"..","en":".."}
  price_coin  int check (price_coin > 0),   -- 동전 가격 (null = 동전으로 구매 불가)
  price_bill  int check (price_bill > 0),   -- 지폐 가격 (null = 지폐로 구매 불가)
  is_free     boolean not null default false,  -- 기본 세트(가입 시 지급)
  license     text not null,        -- own, CC0, purchased(license id)
  status      review_state not null default 'draft'
);

create table public.purchases (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null references public.profiles(id) on delete restrict,
  provider        text not null,      -- portone, toss, stripe, apple, google
  provider_tx_id  text not null,
  product         text not null,      -- item id, bundle id, plus_monthly ...
  amount          int not null,
  currency        char(3) not null,
  state           text not null check (state in ('pending','paid','refunded','failed')),
  created_at      timestamptz not null default now(),
  unique (provider, provider_tx_id)   -- 중복 지급 방지(멱등)
);

create table public.entitlements (
  user_id      uuid not null references public.profiles(id) on delete cascade,
  item_id      text not null references public.items(id),
  purchase_id  uuid references public.purchases(id),
  granted_at   timestamptz not null default now(),
  revoked_at   timestamptz,
  primary key (user_id, item_id)
);

-- ---------------------------------------------------------------------------
-- 화폐 3종
--   coin(동전): 활동으로 모음, 아이템 구매·교환소에 사용, 결제로 살 수 없음, 사용자 간 이동 없음
--   bill(지폐, L$): 결제로만 충전, 아이템·입장권 구매, 만료 없음, 동전으로 바꿀 수 없음
--   수표(쿠폰): 이벤트·특별 활동 보상. 쓰면 동전·아이템·PLUS 일수로 바뀜. 만료 있음
-- 잔액은 wallets, 모든 변동은 wallet_ledger(멱등 키 고유)에 기록. 클라이언트 쓰기 권한 없음
-- ---------------------------------------------------------------------------
create type currency as enum ('coin','bill');

create table public.wallets (
  user_id   uuid not null references public.profiles(id) on delete cascade,
  currency  currency not null,
  balance   bigint not null default 0 check (balance >= 0),
  primary key (user_id, currency)
);

create table public.wallet_ledger (
  id               bigint generated always as identity primary key,
  user_id          uuid not null references public.profiles(id) on delete cascade,
  currency         currency not null,
  delta            bigint not null check (delta <> 0),
  reason           text not null check (reason in ('earn_page','earn_prompt','earn_stamp','earn_era','earn_museum',
                     'voucher','buy_bills','spend_item','spend_ticket','refund','admin_adjust')),
  ref              text,
  idempotency_key  text not null unique,
  created_at       timestamptz not null default now()
);
create index wallet_ledger_user on public.wallet_ledger(user_id, created_at);

-- 지폐 충전 묶음: 7일 이내 미사용분 청약철회를 위해 결제 건별로 잔량 추적 (사용은 먼저 산 것부터)
create table public.bill_lots (
  id           bigint generated always as identity primary key,
  user_id      uuid not null references public.profiles(id) on delete cascade,
  purchase_id  uuid not null unique references public.purchases(id),
  amount       int not null check (amount > 0),
  remaining    int not null,
  created_at   timestamptz not null default now(),
  check (remaining between 0 and amount)
);

create table public.coin_rules (
  reason     text primary key,
  amount     int not null check (amount > 0),
  daily_cap  int not null check (daily_cap >= amount)
);
insert into public.coin_rules values
  ('earn_page', 10, 50),      -- 유효 페이지 완성 (하루 5장분)
  ('earn_prompt', 5, 25),     -- 기억 질문 응답
  ('earn_stamp', 2, 20),      -- 다른 박물관 방문 스탬프
  ('earn_era', 30, 90),       -- 추억 자료 제안 승인
  ('earn_museum', 300, 300);  -- 첫 박물관 완공

create table public.vouchers (
  id               bigint generated always as identity primary key,
  code             text not null unique,
  title            text not null,
  benefit          jsonb not null,   -- {"coin":300} | {"item":"sticker.x"} | {"plus_days":7}
  starts_at        timestamptz not null default now(),
  expires_at       timestamptz not null,
  max_redemptions  int,              -- null = 무제한
  status           review_state not null default 'draft',
  check (expires_at > starts_at)
);

create table public.voucher_redemptions (
  voucher_id   bigint not null references public.vouchers(id),
  user_id      uuid not null references public.profiles(id) on delete cascade,
  redeemed_at  timestamptz not null default now(),
  primary key (voucher_id, user_id)
);

-- 내부: 원장 기록 + 잔액 반영. 같은 멱등 키면 아무것도 안 하고 false
create or replace function public._ledger(p_uid uuid, p_cur currency, p_delta bigint,
  p_reason text, p_ref text, p_key text) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  insert into wallet_ledger(user_id, currency, delta, reason, ref, idempotency_key)
  values (p_uid, p_cur, p_delta, p_reason, p_ref, p_key)
  on conflict (idempotency_key) do nothing;
  if not found then return false; end if;
  insert into wallets(user_id, currency, balance) values (p_uid, p_cur, 0)
  on conflict do nothing;
  update wallets set balance = balance + p_delta where user_id = p_uid and currency = p_cur;
  return true;          -- 잔액이 음수가 되면 check 위반으로 전체 롤백
exception when check_violation then
  raise exception 'INSUFFICIENT_BALANCE';
end $$;

-- 내부: 동전 지급 (일일 상한 적용). 반환 = 실제 지급량
create or replace function public._earn_coins(p_uid uuid, p_reason text, p_ref text) returns int
language plpgsql security definer set search_path = public as $$
declare r coin_rules; today_sum bigint; give int;
begin
  select * into r from coin_rules where reason = p_reason;
  if not found then raise exception 'UNKNOWN_REASON'; end if;
  select coalesce(sum(delta), 0) into today_sum from wallet_ledger
   where user_id = p_uid and currency = 'coin' and reason = p_reason
     and created_at >= date_trunc('day', now() at time zone 'Asia/Seoul') at time zone 'Asia/Seoul';
  give := least(r.amount, r.daily_cap - today_sum);
  if give <= 0 then return 0; end if;
  if _ledger(p_uid, 'coin', give, p_reason, p_ref, p_reason || ':' || p_ref) then return give; end if;
  return 0;
end $$;

-- 클라이언트: 페이지가 유효해지면 동전 받기 (페이지·같은 내용 해시당 1회)
create or replace function public.claim_page_coins(p_page uuid) returns int
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); p pages;
begin
  select * into p from pages where id = p_page and owner_id = uid and deleted_at is null;
  if not found then raise exception 'NO_PAGE'; end if;
  if p.year is null or p.precision = 'unknown' or btrim(p.title) = ''
     or not (char_length(p.body) >= 50 or exists (select 1 from page_assets a where a.page_id = p.id)) then
    raise exception 'PAGE_NOT_VALID';
  end if;
  return _earn_coins(uid, 'earn_page', uid || ':' || coalesce(p.content_hash, p.id::text));
end $$;

-- 클라이언트: 아이템 구매 (동전 또는 지폐 선택)
create or replace function public.buy_item(p_item text, p_currency currency) returns void
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); it items; price int; need int; lot record; take int;
begin
  if uid is null then raise exception 'AUTH_REQUIRED'; end if;
  select * into it from items where id = p_item and status = 'published';
  if not found then raise exception 'NO_ITEM'; end if;
  if exists (select 1 from entitlements where user_id = uid and item_id = p_item and revoked_at is null) then
    raise exception 'ALREADY_OWNED';
  end if;
  price := case p_currency when 'coin' then it.price_coin else it.price_bill end;
  if price is null then raise exception 'NOT_SOLD_FOR_%', upper(p_currency::text); end if;
  perform _ledger(uid, p_currency, -price, 'spend_item', p_item, 'item:' || uid || ':' || p_item || ':' || gen_random_uuid());
  if p_currency = 'bill' then       -- 먼저 산 묶음부터 차감
    need := price;
    for lot in select id, remaining from bill_lots where user_id = uid and remaining > 0
               order by created_at, id for update loop
      take := least(need, lot.remaining);
      update bill_lots set remaining = remaining - take where id = lot.id;
      need := need - take;
      exit when need = 0;
    end loop;
    if need > 0 then raise exception 'BILL_LOT_MISMATCH'; end if;
  end if;
  insert into entitlements(user_id, item_id) values (uid, p_item)
  on conflict (user_id, item_id) do update set revoked_at = null, granted_at = now();
end $$;

-- 클라이언트: 수표(쿠폰) 사용
create or replace function public.redeem_voucher(p_code text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); v vouchers; n int;
begin
  select * into v from vouchers where code = p_code and status = 'published' for update;
  if not found then raise exception 'NO_VOUCHER'; end if;
  if now() < v.starts_at or now() >= v.expires_at then raise exception 'VOUCHER_EXPIRED'; end if;
  if v.max_redemptions is not null then
    select count(*) into n from voucher_redemptions where voucher_id = v.id;
    if n >= v.max_redemptions then raise exception 'VOUCHER_SOLD_OUT'; end if;
  end if;
  insert into voucher_redemptions(voucher_id, user_id) values (v.id, uid);   -- 중복 시 PK 위반
  if v.benefit ? 'coin' then
    perform _ledger(uid, 'coin', (v.benefit->>'coin')::int, 'voucher', p_code, 'voucher:' || v.id || ':' || uid);
  end if;
  if v.benefit ? 'item' then
    insert into entitlements(user_id, item_id) values (uid, v.benefit->>'item') on conflict do nothing;
  end if;
  if v.benefit ? 'plus_days' then
    update profiles set plus_until = greatest(coalesce(plus_until, now()), now())
                                     + make_interval(days => (v.benefit->>'plus_days')::int)
     where id = uid;
  end if;
  return v.benefit;
exception when unique_violation then raise exception 'VOUCHER_ALREADY_USED';
end $$;

-- 결제 서버 전용: 지폐 충전 (payments 검증 후 호출)
create or replace function public.credit_bills(p_purchase uuid, p_amount int) returns void
language plpgsql security definer set search_path = public as $$
declare pu purchases;
begin
  select * into pu from purchases where id = p_purchase and state = 'paid';
  if not found then raise exception 'PURCHASE_NOT_PAID'; end if;
  if _ledger(pu.user_id, 'bill', p_amount, 'buy_bills', p_purchase::text, 'bills:' || p_purchase) then
    insert into bill_lots(user_id, purchase_id, amount, remaining) values (pu.user_id, p_purchase, p_amount, p_amount);
  end if;
end $$;

-- 결제 서버 전용: 지폐 청약철회 (7일 이내, 해당 묶음 전혀 안 쓴 경우만)
create or replace function public.refund_bills(p_purchase uuid) returns int
language plpgsql security definer set search_path = public as $$
declare lot bill_lots;
begin
  select * into lot from bill_lots where purchase_id = p_purchase for update;
  if not found then raise exception 'NO_LOT'; end if;
  if lot.created_at < now() - interval '7 days' then raise exception 'REFUND_WINDOW_PASSED'; end if;
  if lot.remaining < lot.amount then raise exception 'BILLS_ALREADY_USED'; end if;
  perform _ledger(lot.user_id, 'bill', -lot.amount, 'refund', p_purchase::text, 'refund:' || p_purchase);
  update bill_lots set remaining = 0 where id = lot.id;
  update purchases set state = 'refunded' where id = p_purchase;
  return lot.amount;
end $$;

-- ---------------------------------------------------------------------------
-- 행사·방명록·신고
-- ---------------------------------------------------------------------------
create table public.event_spaces (
  id           uuid primary key default gen_random_uuid(),
  host_id      uuid not null references public.profiles(id) on delete cascade,
  kind         text not null check (kind in ('exhibition','birthday_cafe')),
  title        text not null,
  subject_name text,                     -- 아티스트명 등
  is_official  boolean not null default false,   -- 운영자 인증 후에만 true
  starts_at    timestamptz not null,
  ends_at      timestamptz not null check (ends_at > starts_at),
  visibility   visibility not null default 'public',
  capacity     int check (capacity between 1 and 5000)
);

create table public.guestbook (
  id          bigint generated always as identity primary key,
  scope_type  text not null check (scope_type in ('museum','event')),
  scope_id    uuid not null,
  author_id   uuid references public.profiles(id) on delete set null,   -- 탈퇴 시 익명화
  body        text not null check (char_length(body) between 1 and 300),
  hidden      boolean not null default false,
  created_at  timestamptz not null default now()
);

create table public.reports (
  id           bigint generated always as identity primary key,
  reporter_id  uuid references public.profiles(id) on delete set null,
  target_type  text not null,
  target_id    text not null,
  reason       text not null check (reason in ('privacy','copyright','portrait','harassment','illegal','minor','other')),
  detail       text,
  state        text not null default 'open' check (state in ('open','restricted','resolved','rejected')),
  created_at   timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- 휴면·삭제 수명주기
-- ---------------------------------------------------------------------------
create table public.lifecycle_events (
  id       bigint generated always as identity primary key,
  user_id  uuid not null,                    -- 삭제 후에도 감사 목적 보존(본문 없음)
  event    text not null check (event in ('dormant','notice_sent','final_notice','deleted','reactivated')),
  at       timestamptz not null default now(),
  detail   jsonb not null default '{}'
);

create table public.outbox (                 -- 메일 발송·R2 삭제 작업 큐 (Edge Function이 소비)
  id        bigint generated always as identity primary key,
  kind      text not null check (kind in ('email_dormant','email_deletion_notice','email_final_notice','r2_delete_prefix')),
  user_id   uuid not null,
  payload   jsonb not null default '{}',
  attempts  int not null default 0,
  done_at   timestamptz,
  created_at timestamptz not null default now()
);

-- AI 사용량 (일일 한도·비용 기록, service_role 전용. 본문 저장 금지)
create table public.ai_usage (
  user_id     uuid not null references public.profiles(id) on delete cascade,
  day         date not null,
  calls       int not null default 0,
  tokens_in   int not null default 0,
  tokens_out  int not null default 0,
  usd         numeric(10,5) not null default 0,
  primary key (user_id, day)
);

-- 매일 1회 pg_cron 으로 실행: select public.run_lifecycle(now());
create or replace function public.run_lifecycle(t timestamptz default now())
returns table(dormant int, noticed int, final_noticed int, deleted int)
language plpgsql security definer set search_path = public as $$
declare d int := 0; n int := 0; f int := 0; x int := 0; r record;
begin
  -- 기준 시각 = 마지막 로그인과 PLUS 만료 중 늦은 쪽. 보호 대상: PLUS 활성, 보관권 보유
  -- 1) 9개월 → dormant
  for r in select id from profiles
           where state = 'active'
             and greatest(last_seen_at, coalesce(plus_until, last_seen_at)) < t - interval '9 months'
             and not (coalesce(plus_until > t, false) or archive_keep) loop
    update profiles set state = 'dormant' where id = r.id;
    insert into lifecycle_events(user_id, event, at) values (r.id, 'dormant', t);
    insert into outbox(kind, user_id) values ('email_dormant', r.id);
    d := d + 1;
  end loop;
  -- 2) 12개월 → 삭제 예고 (30일 뒤 삭제)
  for r in select id from profiles
           where state = 'dormant'
             and greatest(last_seen_at, coalesce(plus_until, last_seen_at)) < t - interval '12 months'
             and not (coalesce(plus_until > t, false) or archive_keep) loop
    update profiles set state = 'deletion_notice' where id = r.id;
    insert into lifecycle_events(user_id, event, at, detail)
      values (r.id, 'notice_sent', t, jsonb_build_object('delete_after', t + interval '30 days'));
    insert into outbox(kind, user_id, payload)
      values ('email_deletion_notice', r.id, jsonb_build_object('delete_after', t + interval '30 days'));
    n := n + 1;
  end loop;
  -- 3) 예고 후 23일 → 최종 안내 (삭제 7일 전, 1회)
  for r in select p.id from profiles p
           where p.state = 'deletion_notice'
             and exists (select 1 from lifecycle_events e where e.user_id = p.id and e.event = 'notice_sent'
                         and e.at > p.last_seen_at and e.at <= t - interval '23 days')
             and not exists (select 1 from lifecycle_events e where e.user_id = p.id and e.event = 'final_notice'
                         and e.at > p.last_seen_at) loop
    insert into lifecycle_events(user_id, event, at) values (r.id, 'final_notice', t);
    insert into outbox(kind, user_id) values ('email_final_notice', r.id);
    f := f + 1;
  end loop;
  -- 4) 예고 후 30일 → 삭제 (보호 대상 재확인)
  for r in select p.id from profiles p
           where p.state = 'deletion_notice'
             and not (coalesce(p.plus_until > t, false) or p.archive_keep)
             and exists (select 1 from lifecycle_events e where e.user_id = p.id and e.event = 'notice_sent'
                         and e.at > p.last_seen_at and e.at <= t - interval '30 days') loop
    insert into outbox(kind, user_id, payload)
      values ('r2_delete_prefix', r.id, jsonb_build_object('prefix', 'u/' || r.id || '/'));
    insert into lifecycle_events(user_id, event, at) values (r.id, 'deleted', t);
    delete from auth.users where id = r.id;      -- profiles 이하 cascade 삭제
    x := x + 1;
  end loop;
  return query select d, n, f, x;
end $$;

-- 로그인/앱 진입 시 호출: 상태 복귀
create or replace function public.touch_seen() returns void
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); prev account_state;
begin
  select state into prev from profiles where id = uid;
  update profiles set last_seen_at = now(), state = 'active' where id = uid;
  if prev in ('dormant','deletion_notice') then
    insert into lifecycle_events(user_id, event) values (uid, 'reactivated');
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- 공개 프로필 (생일·상태·결제 정보 제외)
-- ---------------------------------------------------------------------------
create or replace view public.public_profiles with (security_barrier) as
  select id, nickname, country_code, bio from public.profiles where state = 'active';

-- RLS 재귀 방지용 헬퍼 (security definer: 정책 안에서 다른 테이블 정책을 다시 타지 않음)
create or replace function public.owns_floor(f_id uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from floors f join museums m on m.id = f.museum_id
                 where f.id = f_id and m.owner_id = auth.uid())
$$;
create or replace function public.owns_page(p_id uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from pages where id = p_id and owner_id = auth.uid())
$$;
create or replace function public.page_on_visible_wall(p_id uuid, viewer uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from wall_slots s where s.page_id = p_id and can_view_floor(s.floor_id, viewer))
$$;
grant execute on function public.owns_floor(uuid), public.owns_page(uuid),
  public.page_on_visible_wall(uuid, uuid) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------
alter table public.profiles          enable row level security;
alter table public.consents          enable row level security;
alter table public.pages             enable row level security;
alter table public.page_assets       enable row level security;
alter table public.page_links        enable row level security;
alter table public.prompts           enable row level security;
alter table public.prompt_responses  enable row level security;
alter table public.era_items         enable row level security;
alter table public.cities            enable row level security;
alter table public.museums           enable row level security;
alter table public.museum_location_history enable row level security;
alter table public.floors            enable row level security;
alter table public.wall_slots        enable row level security;
alter table public.access_grants     enable row level security;
alter table public.reservations      enable row level security;
alter table public.items             enable row level security;
alter table public.purchases         enable row level security;
alter table public.entitlements      enable row level security;
alter table public.event_spaces      enable row level security;
alter table public.guestbook         enable row level security;
alter table public.reports           enable row level security;
alter table public.lifecycle_events  enable row level security;
alter table public.outbox            enable row level security;
alter table public.ai_usage          enable row level security;
alter table public.wallets           enable row level security;
alter table public.wallet_ledger     enable row level security;
alter table public.bill_lots         enable row level security;
alter table public.coin_rules        enable row level security;
alter table public.vouchers          enable row level security;
alter table public.voucher_redemptions enable row level security;

-- profiles: 본인만 (타인은 public_profiles 뷰)
create policy profiles_self_select on public.profiles for select using (id = auth.uid());
create policy profiles_self_insert on public.profiles for insert with check (id = auth.uid());
create policy profiles_self_update on public.profiles for update using (id = auth.uid())
  with check (id = auth.uid());
-- plus_until, state, archive_keep 은 클라이언트가 바꾸지 못하게 컬럼 권한으로 차단
revoke update on public.profiles from authenticated;
grant update (nickname, country_code, birth_day, locale, bio) on public.profiles to authenticated;

create policy consents_self on public.consents for all using (user_id = auth.uid()) with check (user_id = auth.uid());

-- pages: 소유자 전체 권한, 타인은 public + 소유자 active 일 때만 읽기
create policy pages_owner on public.pages for all using (owner_id = auth.uid()) with check (owner_id = auth.uid());
create policy pages_public_read on public.pages for select using (
  visibility = 'public' and deleted_at is null
  and exists (select 1 from public.public_profiles pp where pp.id = owner_id));
-- 전시된 페이지: 해당 층을 볼 수 있으면 읽기. 단 private 페이지는 벽에 걸려 있어도 소유자만 본다
create policy pages_exhibited_read on public.pages for select using (
  deleted_at is null and visibility <> 'private' and public.page_on_visible_wall(id, auth.uid()));

create policy assets_owner on public.page_assets for all using (owner_id = auth.uid()) with check (owner_id = auth.uid());
create policy assets_follow_page on public.page_assets for select using (
  exists (select 1 from public.pages p where p.id = page_id));     -- pages RLS 를 그대로 따름
create policy links_owner on public.page_links for all using (owner_id = auth.uid()) with check (owner_id = auth.uid());
create policy links_follow_page on public.page_links for select using (
  exists (select 1 from public.pages p where p.id = page_id));

create policy prompts_read on public.prompts for select using (status = 'published');
create policy responses_self on public.prompt_responses for all using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy era_read on public.era_items for select using (status = 'published' or suggested_by = auth.uid());
create policy era_suggest on public.era_items for insert with check (suggested_by = auth.uid() and status = 'draft');

create policy cities_read on public.cities for select using (true);

-- museums: 쓰기는 build_museum / change_museum_location 함수로만
create policy museums_owner_read on public.museums for select using (owner_id = auth.uid());
create policy museums_visible_read on public.museums for select using (
  exists (select 1 from public.floors f where f.museum_id = museums.id and public.can_view_floor(f.id, auth.uid())));
create policy museums_owner_update on public.museums for update using (owner_id = auth.uid());
revoke update on public.museums from authenticated;
grant update (style_id, visibility) on public.museums to authenticated;
create policy history_owner on public.museum_location_history for select using (
  exists (select 1 from public.museums m where m.id = museum_id and m.owner_id = auth.uid()));

create policy floors_read on public.floors for select using (public.can_view_floor(id, auth.uid()));
create policy floors_owner_write on public.floors for insert with check (
  exists (select 1 from public.museums m where m.id = museum_id and m.owner_id = auth.uid()));
create policy floors_owner_update on public.floors for update using (
  exists (select 1 from public.museums m where m.id = museum_id and m.owner_id = auth.uid()));
create policy floors_owner_delete on public.floors for delete using (
  floor_index > 1 and exists (select 1 from public.museums m where m.id = museum_id and m.owner_id = auth.uid()));

create policy slots_read on public.wall_slots for select using (public.can_view_floor(floor_id, auth.uid()));
create policy slots_owner_write on public.wall_slots for all using (public.owns_floor(floor_id))
  with check (public.owns_floor(floor_id) and (page_id is null or public.owns_page(page_id)));

create policy grants_owner on public.access_grants for all using (public.owns_floor(floor_id))
  with check (public.owns_floor(floor_id));
create policy grants_grantee_read on public.access_grants for select using (grantee_id = auth.uid());

create policy reservations_self on public.reservations for select using (visitor_id = auth.uid());
create policy reservations_self_insert on public.reservations for insert with check (visitor_id = auth.uid());
create policy reservations_self_delete on public.reservations for delete using (visitor_id = auth.uid());

create policy items_read on public.items for select using (status = 'published');
create policy purchases_self_read on public.purchases for select using (user_id = auth.uid());
create policy entitlements_self_read on public.entitlements for select using (user_id = auth.uid());
-- purchases/entitlements 쓰기 정책 없음 → service_role(결제 검증 함수)만 가능
create policy wallets_self_read on public.wallets for select using (user_id = auth.uid());
create policy ledger_self_read on public.wallet_ledger for select using (user_id = auth.uid());
create policy lots_self_read on public.bill_lots for select using (user_id = auth.uid());
create policy coin_rules_read on public.coin_rules for select using (true);
create policy redemptions_self_read on public.voucher_redemptions for select using (user_id = auth.uid());
-- vouchers: 목록 공개 안 함(코드 추측 방지). redeem_voucher 함수로만 사용

create policy events_read on public.event_spaces for select using (visibility = 'public' or host_id = auth.uid());
create policy events_host on public.event_spaces for all using (host_id = auth.uid())
  with check (host_id = auth.uid() and is_official = false);   -- 공식 표시는 운영자만

create policy guestbook_read on public.guestbook for select using (not hidden or author_id = auth.uid());
create policy guestbook_write on public.guestbook for insert with check (author_id = auth.uid());

create policy reports_write on public.reports for insert with check (reporter_id = auth.uid());
create policy reports_self_read on public.reports for select using (reporter_id = auth.uid());
-- lifecycle_events, outbox, ai_usage: 정책 없음 → service_role 전용
create policy ai_usage_self_read on public.ai_usage for select using (user_id = auth.uid());

-- 클라이언트용: 본인 자격만 조회 (타인 uid 조회 차단)
create or replace function public.my_eligibility()
returns table(distinct_years int, valid_pages int, eligible boolean)
language sql stable security definer set search_path = public as $$
  select * from eligibility(auth.uid())
$$;

-- 함수 실행 권한 (Postgres 기본값은 PUBLIC 실행 허용이므로 먼저 회수)
revoke execute on function public.run_lifecycle(timestamptz) from public;
revoke execute on function public.eligibility(uuid) from public;
revoke execute on function public.is_plus(uuid) from public;
revoke execute on function public._ledger(uuid, currency, bigint, text, text, text) from public;
revoke execute on function public._earn_coins(uuid, text, text) from public;
revoke execute on function public.credit_bills(uuid, int) from public;
revoke execute on function public.refund_bills(uuid) from public;
grant execute on function public.claim_page_coins(uuid), public.buy_item(text, currency),
  public.redeem_voucher(text) to authenticated;
grant execute on function public.is_plus(uuid) to authenticated;
grant execute on function public.my_eligibility(), public.build_museum(bigint, text),
  public.change_museum_location(bigint, interval), public.touch_seen(),
  public.can_view_floor(uuid, uuid) to authenticated;
grant execute on function public.can_view_floor(uuid, uuid) to anon;
