begin;

create table public.reporter_campuses (
  id uuid primary key default gen_random_uuid(),
  name text not null unique check (char_length(btrim(name)) between 1 and 37)
);

create table public.reporter_locations (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.reporter_campuses(id),
  block text not null check (char_length(btrim(block)) between 1 and 30),
  floor text not null check (char_length(btrim(floor)) between 1 and 20),
  room text not null check (char_length(btrim(room)) between 1 and 24),
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  unique (campus_id, block, floor, room)
);

create table public.reporter_location_assignments (
  reporter_id uuid not null references public.reporter_profiles(id) on delete cascade,
  location_id uuid not null references public.reporter_locations(id) on delete cascade,
  primary key (reporter_id, location_id)
);
create index reporter_assignments_by_location on public.reporter_location_assignments(location_id);

alter table public.reporter_campuses enable row level security;
alter table public.reporter_locations enable row level security;
alter table public.reporter_location_assignments enable row level security;
revoke all on public.reporter_campuses, public.reporter_locations,
  public.reporter_location_assignments from public, anon, authenticated;
grant select, insert, update, delete on public.reporter_campuses,
  public.reporter_locations, public.reporter_location_assignments to service_role;

-- Keep the original location label and coordinates as a snapshot on each report.
alter table public.campus_reports add column location_id uuid references public.reporter_locations(id);
create index campus_reports_by_location on public.campus_reports(location_id);

-- The original KL polygon still applies to historical map-based reports.
do $$
declare
  boundary_name text;
  boundary_check text;
begin
  select conname, pg_get_expr(conbin, conrelid) into strict boundary_name, boundary_check
    from pg_constraint
    where conrelid = 'public.campus_reports'::regclass and contype = 'c'
      and pg_get_expr(conbin, conrelid) like '%<@%';
  execute format('alter table public.campus_reports drop constraint %I', boundary_name);
  execute format('alter table public.campus_reports add constraint %I check (location_id is not null or (%s))',
    boundary_name, boundary_check);
end;
$$;

create function public.my_reporter_locations()
returns table (
  id uuid, campus_id uuid, campus text, block text, floor text, room text,
  latitude double precision, longitude double precision
)
language sql stable security definer set search_path = ''
as $$
  select loc.id, campus.id, btrim(campus.name), btrim(loc.block), btrim(loc.floor),
    btrim(loc.room), loc.latitude, loc.longitude
  from public.reporter_location_assignments assignment
  join public.reporter_locations loc on loc.id = assignment.location_id
  join public.reporter_campuses campus on campus.id = loc.campus_id
  where assignment.reporter_id = (select auth.uid())
  order by campus.name, loc.block, loc.floor, loc.room, loc.id;
$$;

revoke all on function public.my_reporter_locations() from public, anon, authenticated;
grant execute on function public.my_reporter_locations() to authenticated;

create or replace function public.submit_campus_report(report jsonb) returns void
language plpgsql security definer set search_path = ''
as $$
declare
  owner_id uuid := auth.uid();
  target_id uuid := (report->>'id')::uuid;
  target_location uuid := (report->>'location_id')::uuid;
  location_label text;
  location_lat double precision;
  location_lng double precision;
begin
  if not exists (select 1 from public.reporter_profiles where id = owner_id) then
    raise exception 'A reporter profile is required';
  end if;

  -- An already committed report remains retryable after an admin changes access.
  if exists (select 1 from public.campus_reports where id = target_id and reporter_id = owner_id) then
    return;
  end if;

  select concat_ws(' · ', btrim(loc.block), btrim(loc.floor), btrim(loc.room), btrim(campus.name)),
         loc.latitude, loc.longitude
    into location_label, location_lat, location_lng
    from public.reporter_location_assignments assignment
    join public.reporter_locations loc on loc.id = assignment.location_id
    join public.reporter_campuses campus on campus.id = loc.campus_id
    where assignment.reporter_id = owner_id and assignment.location_id = target_location
    for share of assignment, loc, campus;
  if not found then
    raise exception using errcode = 'CC001', message = 'An assigned location is required';
  end if;

  insert into public.campus_reports (
    id, reporter_id, location_id, category, venue, latitude, longitude, title, details
  ) values (
    target_id, owner_id, target_location, report->>'category', location_label,
    location_lat, location_lng, report->>'title', report->>'details'
  ) on conflict (id) do nothing;

  if found then
    insert into public.report_updates (report_id, status) values (target_id, 'pending');
  elsif not exists (select 1 from public.campus_reports where id = target_id and reporter_id = owner_id) then
    raise exception 'This report ID is already in use';
  end if;
end;
$$;

commit;
