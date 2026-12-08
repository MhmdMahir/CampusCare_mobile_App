-- Use a disposable shared database with the Admin/Maintenance schema and reporter contract installed.
begin;

insert into auth.users (id, email)
values ('11111111-0000-0000-0000-000000000001','fixture-a@example.invalid'),
       ('11111111-0000-0000-0000-000000000002','fixture-b@example.invalid');

insert into public.users (user_id, auth_id, name, email, role, is_active)
values ('CC-FIXTURE-A', '11111111-0000-0000-0000-000000000001', 'Student A', 'fixture-a@example.invalid', 'student', true),
       ('CC-FIXTURE-B', '11111111-0000-0000-0000-000000000002', 'Staff B', 'fixture-b@example.invalid', 'staff', true);

insert into public.campuses (campus_id, name, map_geojson)
values ('22222222-0000-0000-0000-000000000001','Fixture Campus',
 '{"type":"FeatureCollection","features":[{"properties":{"kind":"boundary"},"geometry":{"type":"Polygon","coordinates":[[[100.29,5.39],[100.31,5.39],[100.31,5.41],[100.29,5.41],[100.29,5.39]]]}}]}');

with v as (
  insert into public.venues (building, floor, room_code, latitude, longitude, campus_id)
  values ('Block C', null, null, 5.4, 100.3, '22222222-0000-0000-0000-000000000001')
  returning venue_id
)
insert into public.venue_assignments (reporter_id, venue_id) select 'CC-FIXTURE-A', venue_id from v;
insert into public.categories(name) values ('Fixture Category');

set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-000000000001',true);
do $$
declare
  payload jsonb;
begin
  if (select role from public.cc_reporter_profile()) <> 'student'
    or (select count(*) from public.cc_reporter_locations()) <> 1
    or (select count(*) from public.cc_reporter_campuses()) <> 1 then
    raise exception 'Expected approved user, assigned venue and published map';
  end if;
  payload := jsonb_build_object(
    'id', '44444444-0000-0000-0000-000000000001',
    'location_id', (select id from public.cc_reporter_locations()),
    'category_id', (select id from public.cc_reporter_categories() where name = 'Fixture Category'),
    'title', 'Fixture Lamp', 'details', 'The lamp is out',
    'reporter_id', 'CC-FIXTURE-B', 'status', 'resolved', 'longitude', 1,
    'photos', jsonb_build_array('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVQIHWP4DwABAgEAHZsowQAAAABJRU5ErkJggg==')
  );
  perform public.cc_submit_report(payload);
  perform public.cc_submit_report(payload);
  if not exists (select 1 from public.cc_reporter_reports() r
      where r.status = 'pending' and r.longitude = 100.3 and jsonb_array_length(r.report_updates) = 1)
    or (select count(*) from public.cc_reporter_photos('44444444-0000-0000-0000-000000000001')) <> 1 then
    raise exception 'Incorrect canonical report, location or replay';
  end if;
  begin
    perform public.cc_submit_feedback('44444444-0000-0000-0000-000000000001', 4, '');
    raise exception 'Accepted feedback for an unresolved report';
  exception when insufficient_privilege then null;
  end;
end;
$$;
reset role;

update public.reports set status = 'in_progress', updated_at = now()
where report_id = '44444444-0000-0000-0000-000000000001' and reporter_id = 'CC-FIXTURE-A';
update public.reports set status = 'resolved', updated_at = now()
where report_id = '44444444-0000-0000-0000-000000000001';
delete from public.venue_assignments where reporter_id = 'CC-FIXTURE-A';

set local role authenticated;
select public.cc_submit_feedback('44444444-0000-0000-0000-000000000001', 4, 'Repair worked');
select public.cc_submit_feedback('44444444-0000-0000-0000-000000000001', 5, '');
do $$
begin
  if exists (select 1 from public.cc_reporter_campuses())
    or not exists (select 1 from public.cc_reporter_reports() where
      jsonb_array_length(report_updates) = 3 and report_feedback ->> 'rating' = '4'
      and report_feedback ? 'created_at') then
    raise exception 'History, assignment revocation or feedback conflict was mishandled';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-000000000002',true);
do $$
begin
  if exists (select 1 from public.cc_reporter_reports())
    or exists (select 1 from public.cc_reporter_locations())
    or exists (select 1 from public.cc_reporter_photos('44444444-0000-0000-0000-000000000001')) then
    raise exception 'Reporter B read another reporter''s records';
  end if;
  begin
    perform public.cc_submit_feedback('44444444-0000-0000-0000-000000000001', 5, '');
    raise exception 'Reporter B modified reporter A feedback';
  exception when insufficient_privilege then null;
  end;
end;
$$;
reset role;

set local role anon;
do $$
begin
  begin
    perform public.cc_reporter_reports();
    raise exception 'Anonymous caller could execute the report RPC';
  exception when insufficient_privilege then null;
  end;
end;
$$;
reset role;

rollback;
