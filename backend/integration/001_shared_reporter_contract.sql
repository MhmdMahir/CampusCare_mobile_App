-- Apply only to the shared Admin/Maintenance schema after a live schema review.
-- This contract uses the existing normalized business tables and leaves their RLS in place.
begin;

do $$
declare
  required_col record;
  venue_type text;
  user_type text;
begin
  for required_col in select * from (values
    ('users', 'user_id'), ('users', 'auth_id'), ('users', 'email'),
    ('users', 'role'), ('users', 'is_active'),
    ('categories', 'category_id'), ('categories', 'name'),
    ('venues', 'venue_id'), ('venues', 'building'), ('venues', 'floor'),
    ('venues', 'room_code'), ('venues', 'latitude'), ('venues', 'longitude'),
    ('reports', 'report_id'), ('reports', 'reporter_id'), ('reports', 'category_id'),
    ('reports', 'venue_id'), ('reports', 'title'), ('reports', 'description'),
    ('reports', 'status'), ('reports', 'created_at'), ('reports', 'updated_at'),
    ('reports', 'rejection_reason'),
    ('feedback', 'report_id'), ('feedback', 'user_email'), ('feedback', 'rating'),
    ('feedback', 'comment'), ('feedback', 'submitted_at')
  ) requirements(table_name, column_name) loop
    if not exists (
      select from information_schema.columns c
      where c.table_schema = 'public' and c.table_name = required_col.table_name
        and c.column_name = required_col.column_name
    ) then
      raise exception 'Shared schema mismatch at %.%. Review the deployed ERD before applying.',
        required_col.table_name, required_col.column_name;
    end if;
  end loop;
  if not exists (
    select from information_schema.columns where table_schema = 'public'
      and table_name = 'reports' and column_name = 'report_id' and udt_name = 'uuid'
  ) then raise exception 'Shared reports.report_id must be UUID'; end if;

  if exists (
    select from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relname in ('users', 'reports', 'feedback')
      and not c.relrowsecurity
  ) then
    raise exception 'Enable and verify the shared users, reports and feedback RLS policies before installing the reporter contract';
  end if;

  if to_regclass('public.campuses') is null then
    create table public.campuses (
      campus_id uuid primary key default gen_random_uuid(),
      name text not null unique check (btrim(name) <> '')
    );
    alter table public.campuses enable row level security;
    revoke all on public.campuses from public, anon, authenticated;
    grant select, insert, update, delete on public.campuses to service_role;
  end if;
  if to_regclass('public.venue_assignments') is null then
    select format_type(atttypid, atttypmod) into strict venue_type from pg_attribute
      where attrelid = 'public.venues'::regclass and attname = 'venue_id';
    select format_type(atttypid, atttypmod) into strict user_type from pg_attribute
      where attrelid = 'public.users'::regclass and attname = 'user_id';
    execute format('create table public.venue_assignments (
      reporter_id %s not null references public.users(user_id) on delete cascade,
      venue_id %s not null references public.venues(venue_id) on delete cascade,
      primary key (reporter_id, venue_id)
    )', user_type, venue_type);
    create index venue_assignments_by_venue on public.venue_assignments(venue_id);
    alter table public.venue_assignments enable row level security;
    revoke all on public.venue_assignments from public, anon, authenticated;
    grant select, insert, update, delete on public.venue_assignments to service_role;
  end if;
end;
$$;

alter table public.campuses add column if not exists map_geojson jsonb;
alter table public.campuses add constraint cc_campus_map_shape check (
  map_geojson is null or ((map_geojson ->> 'type' = 'FeatureCollection') is true
    and (jsonb_typeof(map_geojson -> 'features') = 'array') is true
    and pg_column_size(map_geojson) <= 2097152)
);
alter table public.venues add column if not exists campus_id uuid references public.campuses(campus_id);

-- Supplemental metadata for reporter UI and offline replay. Canonical reports,
-- status, feedback, categories and venues remain in the shared tables.
create table public.cc_reporter_report_details (
  report_id uuid primary key references public.reports(report_id) on delete cascade,
  venue_label text,
  latitude double precision,
  longitude double precision,
  updates jsonb not null default '[]',
  photos jsonb not null default '[]'
);
alter table public.cc_reporter_report_details enable row level security;
revoke all on public.cc_reporter_report_details from public, anon, authenticated;
grant select on public.cc_reporter_report_details to service_role;

create function public.cc_active_reporter()
returns public.users language plpgsql stable security definer set search_path = ''
as $$
declare account public.users;
begin
  select u.* into strict account from public.users u
    where u.auth_id::text = (select auth.uid())::text
      and u.role::text in ('student', 'staff')
      and u.is_active::text in ('true', 't', '1');
  return account;
exception when no_data_found or too_many_rows then
  raise exception using errcode = 'CC002', message = 'An approved reporter profile is required';
end;
$$;

create function public.cc_reporter_profile()
returns table (role text) language sql stable security definer set search_path = ''
as $$ select (public.cc_active_reporter()).role::text $$;

create function public.cc_reporter_categories()
returns table (id text, name text) language sql stable security definer set search_path = ''
as $$
  select c.category_id::text, c.name::text from public.categories c
  where (public.cc_active_reporter()).user_id is not null
  order by c.name, c.category_id
$$;

create function public.cc_reporter_locations()
returns table (id text, campus_id uuid, campus text, block text, floor text, room text,
  latitude double precision, longitude double precision)
language sql stable security definer set search_path = ''
as $$
  select v.venue_id::text, c.campus_id, c.name::text, v.building::text,
    coalesce(nullif(btrim(v.floor::text), ''), 'Unspecified'),
    coalesce(nullif(btrim(v.room_code::text), ''), 'General area'),
    case when v.latitude between -90 and 90 and v.longitude between -180 and 180 then v.latitude::double precision end,
    case when v.latitude between -90 and 90 and v.longitude between -180 and 180 then v.longitude::double precision end
  from public.venue_assignments a
  join public.venues v on v.venue_id = a.venue_id
  join public.campuses c on c.campus_id = v.campus_id
  where a.reporter_id = (public.cc_active_reporter()).user_id
  order by c.name, v.building, v.floor, v.room_code, v.venue_id
$$;

create function public.cc_reporter_campuses()
returns table (id uuid, name text, map_geojson jsonb)
language sql stable security definer set search_path = ''
as $$
  select c.campus_id, c.name::text, c.map_geojson
  from public.campuses c
  where exists (select 1 from public.cc_reporter_locations() l where l.campus_id = c.campus_id)
  order by c.name, c.campus_id
$$;

create function public.cc_reporter_capture_status()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  events jsonb := '[]';
begin
  if tg_op = 'UPDATE' and old.status is not distinct from new.status
    and old.rejection_reason is not distinct from new.rejection_reason then return new; end if;
  if tg_op = 'UPDATE' then
    events := jsonb_build_array(jsonb_build_object('status', replace(old.status::text, 'in_progress', 'inProgress'),
      'created_at', coalesce(old.updated_at, old.created_at), 'note', old.rejection_reason));
  end if;
  insert into public.cc_reporter_report_details(report_id, updates) values (new.report_id,
    events || jsonb_build_array(jsonb_build_object('status', replace(new.status::text, 'in_progress', 'inProgress'),
      'created_at', case when tg_op = 'INSERT' then new.created_at else clock_timestamp() end,
      'note', new.rejection_reason)))
  on conflict (report_id) do update set updates = cc_reporter_report_details.updates ||
    jsonb_build_array(excluded.updates -> -1);
  return new;
end;
$$;

create trigger cc_reporter_capture_status
after insert or update of status, rejection_reason on public.reports
for each row execute function public.cc_reporter_capture_status();

create function public.cc_reporter_reports(target uuid default null)
returns table (
  id uuid, location_id text, category_id text, category text, venue text,
  latitude double precision, longitude double precision, title text, details text,
  status text, created_at timestamptz, report_updates jsonb, report_feedback jsonb
)
language sql stable security definer set search_path = ''
as $$
  select r.report_id, r.venue_id::text, r.category_id::text, coalesce(c.name::text, 'Category unavailable'),
    coalesce(d.venue_label, nullif(concat_ws(' · ', v.building, v.floor, v.room_code, campus.name), ''), 'Venue unavailable'),
    case when d.venue_label is not null then d.latitude else
      case when v.latitude between -90 and 90 and v.longitude between -180 and 180 then v.latitude::double precision end end,
    case when d.venue_label is not null then d.longitude else
      case when v.latitude between -90 and 90 and v.longitude between -180 and 180 then v.longitude::double precision end end,
    r.title::text, coalesce(r.description::text, ''), replace(r.status::text, 'in_progress', 'inProgress'),
    r.created_at::timestamptz,
    coalesce(d.updates, jsonb_build_array(
      jsonb_build_object('status', replace(r.status::text, 'in_progress', 'inProgress'),
        'created_at', coalesce(r.updated_at, r.created_at), 'note', r.rejection_reason))),
    case when f.report_id is not null then jsonb_build_object(
      'rating', f.rating, 'comment', coalesce(f.comment::text, ''), 'created_at', f.submitted_at) end
  from public.reports r
  left join public.categories c on c.category_id = r.category_id
  left join public.venues v on v.venue_id = r.venue_id
  left join public.campuses campus on campus.campus_id = v.campus_id
  left join public.feedback f on f.report_id = r.report_id
  left join public.cc_reporter_report_details d on d.report_id = r.report_id
  where r.reporter_id = (public.cc_active_reporter()).user_id
    and (target is null or r.report_id = target)
  order by r.created_at desc, r.report_id desc
$$;

create function public.cc_submit_report(report jsonb)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  reporter public.users := public.cc_active_reporter();
  location public.venues;
  category public.categories;
  campus_name text;
  target_id uuid := (report ->> 'id')::uuid;
  pictures jsonb := coalesce(report -> 'photos', '[]');
  picture text;
begin
  if exists (select 1 from public.reports r where r.report_id = target_id and r.reporter_id = reporter.user_id) then return; end if;
  select v.* into location
    from public.venues v join public.venue_assignments a on a.venue_id = v.venue_id
    where v.venue_id::text = report ->> 'location_id' and a.reporter_id = reporter.user_id
      and v.campus_id is not null for share of v, a;
  if not found then raise exception using errcode = 'CC001', message = 'An assigned venue is required'; end if;
  select c.name into strict campus_name from public.campuses c where c.campus_id = location.campus_id for share;
  select c.* into category from public.categories c where c.category_id::text = report ->> 'category_id' for share;
  if not found then raise exception using errcode = 'CC003', message = 'Choose an available report category'; end if;
  if coalesce(char_length(btrim(report ->> 'title')), 0) not between 1 and 100
    or coalesce(char_length(btrim(report ->> 'details')), 0) not between 1 and 2000 then
    raise exception using errcode = '22023', message = 'Invalid report title or description';
  end if;
  if jsonb_typeof(pictures) <> 'array' then raise exception 'Invalid photo array'; end if;
  if jsonb_array_length(pictures) > 3 then raise exception 'Too many photos'; end if;
  for picture in select jsonb_array_elements_text(pictures) loop
    if picture is null or length(picture) not between 16 and 1398104
      or not (left(picture, 4) = '/9j/' or left(picture, 11) = 'iVBORw0KGgo')
      or length(decode(picture, 'base64')) not between 12 and 1048576 then
      raise exception using errcode = '22023', message = 'Invalid report photo';
    end if;
  end loop;

  insert into public.reports(report_id, reporter_id, category_id, venue_id, title, description, status, created_at)
  values (target_id, reporter.user_id, category.category_id, location.venue_id,
    btrim(report ->> 'title'), btrim(report ->> 'details'), 'pending', now())
  on conflict (report_id) do nothing;

  if found then
    update public.cc_reporter_report_details d set
      venue_label = concat_ws(' · ', location.building, location.floor, location.room_code, campus_name),
      latitude = case when location.latitude between -90 and 90 and location.longitude between -180 and 180 then location.latitude end,
      longitude = case when location.latitude between -90 and 90 and location.longitude between -180 and 180 then location.longitude end,
      photos = pictures
    where d.report_id = target_id;
  elsif not exists (select 1 from public.reports r where r.report_id = target_id and r.reporter_id = reporter.user_id) then
    raise exception using errcode = '23505', message = 'Report ID is already in use';
  end if;
end;
$$;

create function public.cc_reporter_photos(target uuid)
returns table (data text)
language sql stable security definer set search_path = ''
as $$
  select p.data from public.reports r join public.cc_reporter_report_details d on d.report_id = r.report_id
  cross join lateral jsonb_array_elements_text(d.photos) with ordinality p(data, position)
  where r.report_id = target and r.reporter_id = (public.cc_active_reporter()).user_id
  order by p.position
$$;

create function public.cc_submit_feedback(target uuid, stars integer, message text)
returns void language plpgsql security definer set search_path = ''
as $$
declare reporter public.users := public.cc_active_reporter();
begin
  if stars is null or stars not between 1 and 5 or char_length(coalesce(message, '')) > 1000 then
    raise exception using errcode = '22023', message = 'Invalid feedback';
  end if;
  perform 1 from public.reports r
    where r.report_id = target and r.reporter_id = reporter.user_id and r.status::text = 'resolved'
    for share;
  if not found then raise exception using errcode = '42501', message = 'Feedback requires an owned, resolved report'; end if;
  insert into public.feedback(report_id, user_email, rating, comment, submitted_at)
  values (target, reporter.email, stars, coalesce(message, ''), now())
  on conflict (report_id) do nothing;
end;
$$;

revoke all on function public.cc_active_reporter(), public.cc_reporter_capture_status(),
  public.cc_reporter_profile(), public.cc_reporter_categories(), public.cc_reporter_locations(),
  public.cc_reporter_campuses(), public.cc_reporter_reports(uuid), public.cc_submit_report(jsonb),
  public.cc_reporter_photos(uuid), public.cc_submit_feedback(uuid, integer, text)
  from public, anon, authenticated;
grant execute on function public.cc_reporter_profile(), public.cc_reporter_categories(),
  public.cc_reporter_locations(), public.cc_reporter_campuses(), public.cc_reporter_reports(uuid),
  public.cc_submit_report(jsonb), public.cc_reporter_photos(uuid), public.cc_submit_feedback(uuid, integer, text)
  to authenticated;

commit;
