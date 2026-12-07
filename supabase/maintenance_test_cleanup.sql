delete from reports where report_id::text like '00000000-0000-4000-8000-00000000d0%';
delete from users where user_id in ('TEST-S1', 'TEST-A1', 'TEST-M1');
