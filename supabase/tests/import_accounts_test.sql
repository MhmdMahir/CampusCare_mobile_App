begin;

select set_config(
  'request.jwt.claims',
  json_build_object(
    'email', (select email from "zhenyu-dev-test".users where role = 'admin' limit 1),
    'role', 'authenticated'
  )::text,
  true
);

do $$
declare
  n integer;
  uid uuid;
  failed boolean := false;
begin
  n := "zhenyu-dev-test".import_accounts(
    '[{"campus_id":"9900001","name":"Test One","role":"student"},
      {"campus_id":"9900002","name":"Test Two","role":"staff","department":"IT"}]'::jsonb
  );
  assert n = 2, 'creates_rows: expected 2, got ' || n;
  select id into uid from auth.users
    where email = '9900001@tarc.edu.my' and email_confirmed_at is not null;
  assert uid is not null, 'creates_rows: auth user missing or unconfirmed';
  assert exists (select 1 from auth.identities where user_id = uid and provider = 'email'),
    'creates_rows: identity missing';
  assert exists (select 1 from "zhenyu-dev-test".users where campus_id = '9900001' and role = 'student'),
    'creates_rows: profile missing';

  n := "zhenyu-dev-test".import_accounts(
    '[{"campus_id":"9904512","name":"  TAN Mei Ling ","role":"student"}]'::jsonb
  );
  assert exists (
    select 1 from auth.users
    where email = '9904512@tarc.edu.my'
      and encrypted_password = extensions.crypt('tan04512', encrypted_password)
  ), 'login_password_matches: password is not tan04512';

  n := "zhenyu-dev-test".import_accounts(
    '[{"campus_id":"9900001","name":"Test One","role":"student"},
      {"campus_id":"9900002","name":"Test Two","role":"staff","department":"IT"}]'::jsonb
  );
  assert n = 0, 'reimport_skips: expected 0, got ' || n;
  assert (select count(*) from auth.users where email = '9900001@tarc.edu.my') = 1,
    'reimport_skips: duplicate auth user';

  n := "zhenyu-dev-test".import_accounts(
    '[{"campus_id":"12ab","name":"Bad","role":"student"},
      {"campus_id":"9900003","name":"","role":"student"},
      {"campus_id":"9900004","name":"Good","role":"student"}]'::jsonb
  );
  assert n = 1, 'bad_rows_skipped: expected 1, got ' || n;

  perform set_config(
    'request.jwt.claims',
    '{"email":"nobody@tarc.edu.my","role":"authenticated"}',
    true
  );
  begin
    perform "zhenyu-dev-test".import_accounts(
      '[{"campus_id":"9900005","name":"Nope","role":"student"}]'::jsonb
    );
  exception when others then
    failed := sqlerrm like '%not allowed%';
  end;
  assert failed, 'non_admin_rejected: call was not rejected with not allowed';
end
$$;

rollback;
