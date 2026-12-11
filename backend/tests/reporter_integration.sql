-- Run against a disposable Supabase database after schema.sql and migrations 001–003.
-- Fixtures and changes are rolled back. No production or personal data is required.
begin;

insert into auth.users (id, email)
values ('11111111-0000-0000-0000-000000000001', 'reporter-a@example.invalid'),
       ('11111111-0000-0000-0000-000000000002', 'reporter-b@example.invalid');

insert into public.reporter_profiles (id, role)
values ('11111111-0000-0000-0000-000000000001', 'student'),
       ('11111111-0000-0000-0000-000000000002', 'staff');

set local role service_role;
insert into public.reporter_campuses (id, name, map_geojson)
values ('22222222-0000-0000-0000-000000000001', 'Integration Campus',
  '{"type":"FeatureCollection","features":[{"properties":{"kind":"boundary"},"geometry":{"type":"Polygon","coordinates":[[[100.29,5.39],[100.31,5.39],[100.31,5.41],[100.29,5.41],[100.29,5.39]]]}}]}'),
  ('22222222-0000-0000-0000-000000000002', 'Other Campus', null);
insert into public.reporter_locations (id, campus_id, block, floor, room, latitude, longitude)
values ('33333333-0000-0000-0000-000000000001', '22222222-0000-0000-0000-000000000001',
  'Block A', 'Ground', 'A101', 5.4, 100.3);
insert into public.reporter_location_assignments (reporter_id, location_id)
values ('11111111-0000-0000-0000-000000000001', '33333333-0000-0000-0000-000000000001');
reset role;

set local role authenticated;
select set_config('request.jwt.claim.sub', '11111111-0000-0000-0000-000000000001', true);
do $$
begin
  if (select count(*) from public.my_reporter_campuses()) <> 1
    or (select count(*) from public.my_reporter_locations()) <> 1 then
    raise exception 'Reporter A cannot see the expected campus and venue';
  end if;
  if (select map_geojson ->> 'type' from public.my_reporter_campuses()) <> 'FeatureCollection' then
    raise exception 'The published campus map was not returned';
  end if;
  begin
    update public.reporter_campuses set name = 'Changed';
    raise exception 'Reporter unexpectedly edited the campus catalog';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.reporter_location_assignments values
      ('11111111-0000-0000-0000-000000000002','33333333-0000-0000-0000-000000000001');
    raise exception 'Reporter unexpectedly altered the assignment table';
  exception when insufficient_privilege then null;
  end;
end;
$$;

select public.submit_campus_report_with_photos('{
  "id":"44444444-0000-0000-0000-000000000001",
  "location_id":"33333333-0000-0000-0000-000000000001",
  "category":"Electrical and lighting",
  "title":"Lamp",
  "details":"Lamp is out",
  "latitude":0,
  "longitude":0,
  "photos":["iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVQIHWP4DwABAgEAHZsowQAAAABJRU5ErkJggg=="]
}');

do $$
begin
  if not exists (
    select 1 from public.campus_reports
    where id = '44444444-0000-0000-0000-000000000001'
      and latitude = 5.4 and longitude = 100.3 and status = 'pending'
      and venue = 'Block A · Ground · A101 · Integration Campus'
  ) then
    raise exception 'Submission did not use the assigned location snapshot';
  end if;
  begin
    insert into public.report_feedback (report_id, reporter_id, rating, comment)
    values ('44444444-0000-0000-0000-000000000001', '11111111-0000-0000-0000-000000000001', 4, '');
    raise exception 'Feedback was unexpectedly accepted before resolution';
  exception when insufficient_privilege then null;
  end;
end;
$$;
reset role;

set local role service_role;
select public.advance_campus_report('44444444-0000-0000-0000-000000000001', 'inProgress');
select public.advance_campus_report('44444444-0000-0000-0000-000000000001', 'resolved', 'Fixed');
delete from public.reporter_location_assignments where reporter_id = '11111111-0000-0000-0000-000000000001';
reset role;

set local role authenticated;
insert into public.report_feedback (report_id, reporter_id, rating, comment)
values ('44444444-0000-0000-0000-000000000001', '11111111-0000-0000-0000-000000000001', 4, 'Thank you');
insert into public.report_feedback (report_id, reporter_id, rating, comment)
values ('44444444-0000-0000-0000-000000000001', '11111111-0000-0000-0000-000000000001', 5, '')
on conflict (report_id) do nothing;

select public.submit_campus_report('{
  "id":"44444444-0000-0000-0000-000000000001",
  "location_id":"33333333-0000-0000-0000-000000000001",
  "category":"Electrical and lighting",
  "title":"Retry",
  "details":"Retry"
}');
do $$
begin
  if exists (select 1 from public.my_reporter_campuses())
    or (select count(*) from public.report_updates) <> 3
    or not exists (select 1 from public.report_feedback where rating = 4 and created_at is not null)
    or (select count(*) from public.report_photos) <> 1 then
    raise exception 'Revocation, existing report history, feedback or photo retry integrity failed';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub', '11111111-0000-0000-0000-000000000002', true);
do $$
begin
  if exists (select 1 from public.my_reporter_locations())
    or exists (select 1 from public.my_reporter_campuses())
    or exists (select 1 from public.campus_reports)
    or exists (select 1 from public.report_updates)
    or exists (select 1 from public.report_feedback)
    or exists (select 1 from public.report_photos) then
    raise exception 'Reporter B can see reporter A data';
  end if;
  begin
    perform public.submit_campus_report('{
      "id":"44444444-0000-0000-0000-000000000002",
      "location_id":"33333333-0000-0000-0000-000000000001",
      "category":"Electrical and lighting",
      "title":"Unauthorized",
      "details":"Unauthorized"
    }');
    raise exception 'Reporter B created a report at an unassigned venue';
  exception when sqlstate 'CC001' then null;
  end;
end;
$$;
reset role;

set local role anon;
do $$
begin
  begin
    perform public.my_reporter_campuses();
    raise exception 'Anonymous caller could load campus maps';
  exception when insufficient_privilege then null;
  end;
end;
$$;
reset role;

rollback;
