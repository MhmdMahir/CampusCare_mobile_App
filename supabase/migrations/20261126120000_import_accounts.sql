create or replace function "zhenyu-dev-test".import_accounts(rows jsonb)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  r jsonb;
  cid text;
  nm text;
  mail text;
  pw text;
  uid uuid;
  created integer := 0;
begin
  if not private.is_admin() then
    raise exception 'not allowed';
  end if;

  for r in select * from jsonb_array_elements(rows) loop
    cid := trim(coalesce(r ->> 'campus_id', ''));
    nm := trim(coalesce(r ->> 'name', ''));
    mail := cid || '@tarc.edu.my';

    continue when cid !~ '^[0-9]{5,}$' or nm = '';
    continue when exists (select 1 from auth.users where email = mail)
      or exists (select 1 from "zhenyu-dev-test".users where email = mail or campus_id = cid);

    pw := lower(split_part(nm, ' ', 1)) || right(cid, 5);
    uid := gen_random_uuid();

    insert into auth.users (
      instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
      confirmation_token, recovery_token, email_change_token_new, email_change
    ) values (
      '00000000-0000-0000-0000-000000000000', uid, 'authenticated', 'authenticated',
      mail, extensions.crypt(pw, extensions.gen_salt('bf')), now(),
      jsonb_build_object('provider', 'email', 'providers', jsonb_build_array('email'), 'role', r ->> 'role'),
      jsonb_build_object('name', nm), now(), now(),
      '', '', '', ''
    );

    insert into auth.identities (
      id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at
    ) values (
      gen_random_uuid(), uid, uid::text, 'email',
      jsonb_build_object('sub', uid::text, 'email', mail, 'email_verified', true),
      now(), now(), now()
    );

    insert into "zhenyu-dev-test".users (name, email, role, campus_id, faculty, department, joined_at)
    values (nm, mail, r ->> 'role', cid, r ->> 'faculty', r ->> 'department', now());

    created := created + 1;
  end loop;

  return created;
end;
$$;

revoke execute on function "zhenyu-dev-test".import_accounts(jsonb) from public, anon;
grant execute on function "zhenyu-dev-test".import_accounts(jsonb) to authenticated;
