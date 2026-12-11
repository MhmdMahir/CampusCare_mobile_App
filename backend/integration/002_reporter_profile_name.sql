begin;

drop function public.cc_reporter_profile();

create function public.cc_reporter_profile()
returns table (role text, name text)
language sql stable security definer set search_path = ''
as $$
  select account.role::text, nullif(btrim(to_jsonb(account) ->> 'name'), '')
  from public.cc_active_reporter() as account
$$;

revoke all on function public.cc_reporter_profile() from public, anon, authenticated;
grant execute on function public.cc_reporter_profile() to authenticated;

commit;
