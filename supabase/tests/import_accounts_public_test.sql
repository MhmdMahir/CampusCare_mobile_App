begin;

do $$
declare
  admin_auth uuid := gen_random_uuid();
  res jsonb;
  uid uuid;
  failed boolean := false;
begin
  insert into auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change_token_new, email_change,
    email_change_token_current, phone_change, phone_change_token, reauthentication_token
  ) values (
    '00000000-0000-0000-0000-000000000000', admin_auth, 'authenticated', 'authenticated',
    'testadmin@tarc.edu.my', '', now(), '{}', '{}', now(), now(),
    '', '', '', '', '', '', '', ''
  );
  insert into public.users (user_id, auth_id, name, email, role)
  values ('9990001', admin_auth, 'Test Admin', 'testadmin@tarc.edu.my', 'admin');
  perform set_config(
    'request.jwt.claims',
    json_build_object('sub', admin_auth, 'role', 'authenticated')::text,
    true
  );

  set local role authenticated;
  res := public.import_accounts(
    '[{"user_id":"9900001","name":"Test One","role":"student"},
      {"user_id":"9900002","name":"Test Two","role":"staff"}]'::jsonb
  );
  reset role;
  assert (res ->> 'created')::int = 2, 'creates_rows: expected 2, got ' || res::text;
  select id into uid from auth.users
    where email = '9900001@tarc.edu.my' and email_confirmed_at is not null;
  assert uid is not null, 'creates_rows: auth user missing or unconfirmed';
  assert exists (select 1 from auth.identities where user_id = uid and provider = 'email'),
    'creates_rows: identity missing';
  assert exists (
    select 1 from public.users
    where user_id = '9900001' and role = 'student' and auth_id = uid
  ), 'creates_rows: profile missing or not linked to auth user';
  assert exists (
    select 1 from auth.users where id = uid
      and email_change_token_current = '' and phone_change = ''
      and phone_change_token = '' and reauthentication_token = ''
  ), 'creates_rows: token columns not empty strings';

  set local role authenticated;
  res := public.import_accounts(
    '[{"user_id":"9904512","name":"  TAN Mei Ling ","role":"student"}]'::jsonb
  );
  reset role;
  assert exists (
    select 1 from auth.users
    where email = '9904512@tarc.edu.my'
      and encrypted_password = extensions.crypt('tan04512', encrypted_password)
  ), 'login_password_matches: password is not tan04512';

  set local role authenticated;
  res := public.import_accounts(
    '[{"user_id":"9900001","name":"Test One","role":"student"},
      {"user_id":"9900002","name":"Test Two","role":"staff"}]'::jsonb
  );
  reset role;
  assert (res ->> 'created')::int = 0, 'reimport_skips: expected 0, got ' || res::text;
  assert res -> 'skipped' = '["9900001","9900002"]'::jsonb, 'reimport_skips: skipped was ' || res::text;
  assert (select count(*) from auth.users where email = '9900001@tarc.edu.my') = 1,
    'reimport_skips: duplicate auth user';

  set local role authenticated;
  res := public.import_accounts(
    '[{"user_id":"12ab","name":"Bad","role":"student"},
      {"user_id":"9900003","name":"","role":"student"},
      {"user_id":"9900004","name":"Good","role":"student"}]'::jsonb
  );
  reset role;
  assert (res ->> 'created')::int = 1, 'bad_rows_skipped: expected 1, got ' || res::text;

  set local role authenticated;
  res := public.import_accounts(
    '[{"user_id":"9900006","name":"X","role":"boss"}]'::jsonb
  );
  reset role;
  assert (res ->> 'created')::int = 0 and res -> 'skipped' = '["9900006"]'::jsonb,
    'role_rejected: got ' || res::text;

  set local role anon;
  begin
    perform public.import_accounts('[]'::jsonb);
  exception when others then
    failed := sqlerrm like '%permission denied%';
  end;
  reset role;
  assert failed, 'anon_denied: anon call was not denied';

  failed := false;
  perform set_config(
    'request.jwt.claims',
    json_build_object('sub', gen_random_uuid(), 'role', 'authenticated')::text,
    true
  );
  set local role authenticated;
  begin
    perform public.import_accounts(
      '[{"user_id":"9900005","name":"Nope","role":"student"}]'::jsonb
    );
  exception when others then
    failed := sqlerrm like '%not allowed%';
  end;
  reset role;
  assert failed, 'non_admin_rejected: call was not rejected with not allowed';
end
$$;

rollback;
