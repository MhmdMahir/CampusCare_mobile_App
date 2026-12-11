begin;

create table public.report_photos (
  report_id uuid not null references public.campus_reports(id) on delete cascade,
  position integer not null check (position between 1 and 3),
  data text not null check (
    length(data) between 16 and 1398104 and
    (left(data, 4) = '/9j/' or left(data, 11) = 'iVBORw0KGgo') and
    length(decode(data, 'base64')) between 12 and 1048576
  ),
  primary key (report_id, position)
);

alter table public.report_photos enable row level security;
revoke all on public.report_photos from anon, authenticated;
grant select on public.report_photos to authenticated, service_role;
create policy read_own_report_photos on public.report_photos
  for select to authenticated using (
    exists (select 1 from public.campus_reports report
            where report.id = report_id and report.reporter_id = (select auth.uid()))
  );

create function public.submit_campus_report_with_photos(report jsonb) returns void
language plpgsql security definer set search_path = ''
as $$
declare
  target_id uuid := (report->>'id')::uuid;
  photo_items jsonb := report->'photos';
begin
  if photo_items is null or jsonb_typeof(photo_items) <> 'array' then
    raise exception 'Expected a photo array';
  end if;
  if jsonb_array_length(photo_items) not between 1 and 3 then
    raise exception 'Supply one to three photos';
  end if;

  perform public.submit_campus_report(report);
  -- Serialize retries for this report and keep the originally attached photos.
  perform 1 from public.campus_reports where id = target_id for update;
  if not exists (select 1 from public.report_photos where report_id = target_id) then
    insert into public.report_photos (report_id, position, data)
      select target_id, ordinality, item
      from jsonb_array_elements_text(photo_items) with ordinality as photos(item, ordinality);
  end if;
end;
$$;

revoke all on function public.submit_campus_report_with_photos(jsonb) from public, anon, authenticated;
grant execute on function public.submit_campus_report_with_photos(jsonb) to authenticated;

commit;
