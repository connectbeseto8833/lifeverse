begin;

-- Keep incomplete cards for editorial review without exposing them.
update public.era_items
set status = 'review'
where status = 'published'
  and (source_url is null or source_url !~ '[^[:space:]]'
    or license is null or license !~ '[^[:space:]]');

alter table public.era_items
  drop constraint era_published_needs_source,
  add constraint era_published_needs_source check (
    status <> 'published' or (
      source_url is not null and source_url ~ '[^[:space:]]'
      and license is not null and license ~ '[^[:space:]]'
    )
  );

commit;
