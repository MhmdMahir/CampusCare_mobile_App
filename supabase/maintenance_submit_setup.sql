create or replace function public.submit_task_completion(
  p_task_id uuid,
  p_submitted_by text,
  p_details text,
  p_photo_url text
)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_submission_id uuid;
  v_updated integer;
begin
  update public.tasks
     set status = 'pending_review'
   where task_id = p_task_id
     and assigned_to = p_submitted_by
     and status in ('assigned', 'rework', 'overdue');

  get diagnostics v_updated = row_count;
  if v_updated = 0 then
    raise exception 'This task cannot be submitted right now';
  end if;

  insert into public.task_submissions (task_id, submitted_by, details, photo_url)
  values (p_task_id, p_submitted_by, p_details, p_photo_url)
  returning submission_id into v_submission_id;

  return v_submission_id;
end;
$$;

grant execute on function public.submit_task_completion(uuid, text, text, text)
  to anon, authenticated;

grant insert on public.task_submissions to anon, authenticated;

drop policy if exists "completion photos upload" on storage.objects;
create policy "completion photos upload"
  on storage.objects for insert to anon, authenticated
  with check (bucket_id = 'Completion_images');

drop policy if exists "completion photos read" on storage.objects;
create policy "completion photos read"
  on storage.objects for select to anon, authenticated
  using (bucket_id = 'Completion_images');
