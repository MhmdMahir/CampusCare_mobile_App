grant select, update on public.notifications to anon, authenticated;
grant select on public.users to anon, authenticated;

create policy "test read notifications" on public.notifications
  for select to anon
  using (recipient_id = 'TEST-M1');

create policy "test mark notifications read" on public.notifications
  for update to anon
  using (recipient_id = 'TEST-M1')
  with check (recipient_id = 'TEST-M1');

create policy "test read profile" on public.users
  for select to anon
  using (user_id = 'TEST-M1');

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'notifications'
  ) then
    alter publication supabase_realtime add table public.notifications;
  end if;
end $$;

insert into notifications (notification_id, recipient_id, report_id, type, message, is_read, created_at)
select v.notification_id, 'TEST-M1', v.report_id, v.type, v.message, v.is_read, v.created_at
from (values
  ('00000000-0000-4000-8000-0000000a0001'::uuid, '00000000-0000-4000-8000-00000000d008'::uuid,
   'taskCreated', 'New task: Broken ceiling fan', false, now() - interval '20 minutes'),
  ('00000000-0000-4000-8000-0000000a0002'::uuid, '00000000-0000-4000-8000-00000000d006'::uuid,
   'taskCreated', 'New task: Aircon dripping water', false, now() - interval '3 hours'),
  ('00000000-0000-4000-8000-0000000a0003'::uuid, '00000000-0000-4000-8000-00000000d001'::uuid,
   'submissionApproved', 'Your work on "Aircon airflow is small" was approved.', true, now() - interval '1 day')
) as v(notification_id, report_id, type, message, is_read, created_at)
join reports r on r.report_id = v.report_id
on conflict do nothing;
