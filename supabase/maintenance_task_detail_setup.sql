grant select on public.task_submissions to anon, authenticated;

insert into task_submissions (submission_id, task_id, submitted_by, details, status, rejection_reason, reviewed_by, submitted_at, reviewed_at)
select v.submission_id, v.task_id, 'TEST-M1', v.details, v.status, v.rejection_reason, v.reviewed_by, v.submitted_at, v.reviewed_at
from (values
  ('00000000-0000-4000-8000-00000000f001'::uuid, '00000000-0000-4000-8000-00000000e001'::uuid,
   'Removed and washed both filters, dried and refitted. Airflow back to normal.',
   'approved', null, 'TEST-A1', now() - interval '1 day', now()),
  ('00000000-0000-4000-8000-00000000f002'::uuid, '00000000-0000-4000-8000-00000000e002'::uuid,
   'Replaced the washer and resealed the joint.',
   'rejected', 'Water still drips from the joint after 10 minutes.', 'TEST-A1', now() - interval '2 days', now() - interval '1 day'),
  ('00000000-0000-4000-8000-00000000f005'::uuid, '00000000-0000-4000-8000-00000000e005'::uuid,
   'Tightened the hinge screws and added a new hinge pin.',
   'pending', null, null, now() - interval '3 hours', null)
) as v(submission_id, task_id, details, status, rejection_reason, reviewed_by, submitted_at, reviewed_at)
join tasks t on t.task_id = v.task_id
on conflict do nothing;