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
    -- Remove owned slots before page deletion can SET NULL on a slot whose floor is being deleted.
    delete from wall_slots as slot
      using floors as floor, museums as museum
      where slot.floor_id = floor.id
        and floor.museum_id = museum.id
        and museum.owner_id = r.id;
    delete from auth.users where id = r.id;      -- profiles 이하 cascade 삭제
    x := x + 1;
  end loop;
  return query select d, n, f, x;
end $$;
