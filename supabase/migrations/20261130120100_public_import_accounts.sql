create function public.import_accounts(rows jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r jsonb;
  uid text;
  nm text;
  rl text;
  mail text;
  pw text;
  auth_uid uuid;
  created integer := 0;
  skipped text[] := '{}';
begin
  if (select private.app_role()) is distinct from 'admin' then
    raise exception 'not allowed';
  end if;

  for r in select * from jsonb_array_elements(rows) loop
    uid := trim(coalesce(r ->> 'user_id', ''));
    nm := trim(coalesce(r ->> 'name', ''));
    rl := coalesce(r ->> 'role', '');
    mail := uid || '@tarc.edu.my';

    if uid !~ '^[0-9]{5,}$'
      or nm = ''
      or rl not in ('student', 'staff', 'maintenance', 'admin')
      or exists (select 1 from auth.users where email = mail)
      or exists (select 1 from public.users where email = mail or user_id = uid)
    then
      skipped := skipped || uid;
      continue;
    end if;

    pw := lower(split_part(nm, ' ', 1)) || right(uid, 5);
    auth_uid := gen_random_uuid();

    insert into auth.users (
      instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
      confirmation_token, recovery_token, email_change_token_new, email_change,
      email_change_token_current, phone_change, phone_change_token, reauthentication_token
    ) values (
      '00000000-0000-0000-0000-000000000000', auth_uid, 'authenticated', 'authenticated',
      mail, extensions.crypt(pw, extensions.gen_salt('bf')), now(),
      jsonb_build_object('provider', 'email', 'providers', jsonb_build_array('email'), 'role', rl),
      jsonb_build_object('name', nm), now(), now(),
      '', '', '', '',
      '', '', '', ''
    );

    insert into auth.identities (
      id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at
    ) values (
      gen_random_uuid(), auth_uid, auth_uid::text, 'email',
      jsonb_build_object('sub', auth_uid::text, 'email', mail, 'email_verified', true),
      now(), now(), now()
    );

    insert into public.users (user_id, auth_id, name, email, role)
    values (uid, auth_uid, nm, mail, rl);

    created := created + 1;
  end loop;

  return jsonb_build_object('created', created, 'skipped', to_jsonb(skipped));
end;
$$;

revoke execute on function public.import_accounts(jsonb) from public, anon;
grant execute on function public.import_accounts(jsonb) to authenticated;
