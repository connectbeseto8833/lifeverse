alter table public.era_items
  drop constraint era_published_needs_source,
  add constraint era_published_needs_source check (
    status <> 'published' or (source_url is not null and license is not null)
  );
-- Cards moved to review remain there for editorial approval.
