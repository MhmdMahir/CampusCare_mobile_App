create table public.feedback (
  feedback_id uuid primary key default gen_random_uuid(),
  report_id uuid not null unique references public.reports (report_id) on delete cascade,
  user_email text not null,
  rating integer not null check (rating between 1 and 5),
  comment text,
  submitted_at timestamptz not null default now()
);

alter table public.feedback enable row level security;

revoke all on public.feedback from anon;
grant select, insert, update, delete on public.feedback to authenticated;

create policy "feedback: reporter submits"
  on public.feedback for insert to authenticated
  with check (
    user_email = (select auth.jwt() ->> 'email')
    and exists (
      select 1 from public.reports r
      where r.report_id = feedback.report_id
        and r.reporter_id = (select private.app_user_id())
        and r.status = 'resolved'
    )
  );

create policy "feedback: read own or admin"
  on public.feedback for select to authenticated
  using (
    user_email = (select auth.jwt() ->> 'email')
    or (select private.app_role()) = 'admin'
  );

create policy "feedback: update own"
  on public.feedback for update to authenticated
  using (user_email = (select auth.jwt() ->> 'email'))
  with check (user_email = (select auth.jwt() ->> 'email'));

create policy "feedback: admin delete"
  on public.feedback for delete to authenticated
  using ((select private.app_role()) = 'admin');
