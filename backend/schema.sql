begin;

create type public.reporter_role as enum ('student', 'staff');
create type public.campus_report_status as enum ('pending', 'inProgress', 'invalid', 'resolved');

create table public.reporter_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role public.reporter_role not null
);

create table public.campus_reports (
  id uuid primary key,
  reporter_id uuid not null references public.reporter_profiles(id),
  category text not null check (category in (
    'Electrical and lighting', 'Plumbing and water', 'Air conditioning',
    'Furniture and fixtures', 'Cleanliness and waste', 'Safety and accessibility',
    'Other facilities issue'
  )),
  venue text not null check (char_length(btrim(venue)) between 1 and 120),
  latitude double precision not null,
  longitude double precision not null,
  title text not null check (char_length(btrim(title)) between 1 and 100),
  details text not null check (char_length(btrim(details)) between 1 and 2000),
  status public.campus_report_status not null default 'pending',
  created_at timestamptz not null default now(),
  unique (id, reporter_id),
  -- OpenStreetMap way 421754739. Coordinate order is longitude, latitude.
  check (point(longitude, latitude) <@ polygon '((101.7248779,3.2168235),(101.7256488,3.2174668),(101.7256794,3.2177158),(101.726406,3.2181519),(101.7270506,3.2183938),(101.7282973,3.2183954),(101.7292789,3.2183505),(101.7306461,3.218533),(101.7318332,3.2184341),(101.7341577,3.2184227),(101.7341734,3.2171545),(101.7345021,3.2172294),(101.734667,3.217373),(101.7354553,3.2184446),(101.7356951,3.2181939),(101.7354796,3.2180063),(101.7351553,3.2176121),(101.7349774,3.2171743),(101.7351836,3.2168512),(101.7352492,3.2163668),(101.7358183,3.2164324),(101.7358953,3.2159552),(101.7355741,3.215813),(101.734729,3.2157603),(101.7343225,3.2156779),(101.7338717,3.2156474),(101.733425,3.2155203),(101.7330312,3.2153056),(101.7324152,3.2148373),(101.7317368,3.2143536),(101.7314919,3.2140305),(101.7313806,3.213976),(101.7304977,3.2145949),(101.7300605,3.2150169),(101.7299843,3.2151121),(101.7296452,3.2152326),(101.7293113,3.2152556),(101.7290423,3.2152276),(101.7284914,3.215077),(101.7282689,3.2150047),(101.7277252,3.21451),(101.7273667,3.214138),(101.7270742,3.2137653),(101.7269242,3.2136495),(101.7267576,3.2135388),(101.7261481,3.2132686),(101.7259625,3.2133481),(101.7259025,3.2141702),(101.7257337,3.214795),(101.7252646,3.2159169),(101.7248592,3.2166502))')
);

create index campus_reports_by_reporter on public.campus_reports(reporter_id, created_at desc);

create table public.report_updates (
  id bigint generated always as identity primary key,
  report_id uuid not null references public.campus_reports(id) on delete cascade,
  status public.campus_report_status not null,
  note text check (note is null or char_length(note) <= 1500),
  created_at timestamptz not null default clock_timestamp(),
  check (status <> 'invalid' or coalesce(char_length(btrim(note)), 0) > 0)
);

create index report_updates_by_report on public.report_updates(report_id);

create table public.report_feedback (
  report_id uuid primary key,
  reporter_id uuid not null,
  rating integer not null check (rating between 1 and 5),
  comment text not null default '' check (char_length(comment) <= 1000),
  created_at timestamptz not null default now(),
  foreign key (report_id, reporter_id) references public.campus_reports(id, reporter_id) on delete cascade
);

alter table public.reporter_profiles enable row level security;
alter table public.campus_reports enable row level security;
alter table public.report_updates enable row level security;
alter table public.report_feedback enable row level security;

revoke all on public.reporter_profiles, public.campus_reports, public.report_updates, public.report_feedback
  from anon, authenticated;
grant select on public.reporter_profiles, public.campus_reports, public.report_updates, public.report_feedback
  to authenticated, service_role;
grant insert (report_id, reporter_id, rating, comment) on public.report_feedback to authenticated;

create policy read_own_profile on public.reporter_profiles
  for select to authenticated using (id = (select auth.uid()));
create policy read_own_reports on public.campus_reports
  for select to authenticated using (reporter_id = (select auth.uid()));
create policy read_own_updates on public.report_updates for select to authenticated using (
  exists (select 1 from public.campus_reports report
          where report.id = report_id and report.reporter_id = (select auth.uid()))
);
create policy read_own_feedback on public.report_feedback
  for select to authenticated using (reporter_id = (select auth.uid()));
create policy submit_own_resolved_feedback on public.report_feedback for insert to authenticated with check (
  reporter_id = (select auth.uid()) and
  exists (select 1 from public.campus_reports report
          where report.id = report_id and report.reporter_id = (select auth.uid())
            and report.status = 'resolved')
);

create function public.submit_campus_report(report jsonb) returns void
language plpgsql security definer set search_path = ''
as $$
declare
  owner_id uuid := auth.uid();
  report_id uuid := (report->>'id')::uuid;
begin
  if not exists (select 1 from public.reporter_profiles where id = owner_id) then
    raise exception 'A reporter profile is required';
  end if;
  insert into public.campus_reports (id, reporter_id, category, venue, latitude, longitude, title, details)
    values (report_id, owner_id, report->>'category', report->>'venue',
      (report->>'latitude')::double precision, (report->>'longitude')::double precision,
      report->>'title', report->>'details')
    on conflict (id) do nothing;
  if found then
    insert into public.report_updates (report_id, status) values (report_id, 'pending');
  elsif not exists (select 1 from public.campus_reports where id = report_id and reporter_id = owner_id) then
    raise exception 'This report ID is already in use';
  end if;
end;
$$;

revoke all on function public.submit_campus_report(jsonb) from public, anon, authenticated;
grant execute on function public.submit_campus_report(jsonb) to authenticated;

create function public.advance_campus_report(
  report_id uuid, next_status public.campus_report_status, note text default null
) returns void
language plpgsql security definer set search_path = ''
as $$
declare
  current_status public.campus_report_status;
begin
  select status into strict current_status from public.campus_reports where id = report_id for update;
  if current_status = next_status then
    return;
  end if;
  if not coalesce(
    (current_status = 'pending' and next_status in ('inProgress', 'invalid')) or
    (current_status = 'inProgress' and next_status = 'resolved'), false
  ) then
    raise exception 'Invalid report transition';
  end if;
  update public.campus_reports set status = next_status where id = report_id;
  insert into public.report_updates (report_id, status, note)
    values (report_id, next_status, nullif(btrim(note), ''));
end;
$$;

revoke all on function public.advance_campus_report(uuid, public.campus_report_status, text)
  from public, anon, authenticated;
grant execute on function public.advance_campus_report(uuid, public.campus_report_status, text)
  to service_role;

commit;
