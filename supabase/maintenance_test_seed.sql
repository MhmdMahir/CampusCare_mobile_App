insert into users (user_id, name, email, role) values
  ('TEST-S1', 'Test Student', 'test-s1@example.com', 'student'),
  ('TEST-A1', 'Test Admin', 'test-a1@example.com', 'admin'),
  ('TEST-M1', 'Test Worker', 'test-m1@example.com', 'maintenance')
on conflict do nothing;

insert into categories (name) values
  ('Electrical'), ('Plumbing'), ('Furniture'), ('Air-cond')
on conflict (name) do nothing;

insert into venues (building, floor, room_code) values
  ('Block A', '1', 'A102'),
  ('Library', '2', null),
  ('Block B', '2', 'H205'),
  ('Block D', '2', 'D205'),
  ('Block B', '2', 'B210'),
  ('Block D', '2', 'D201'),
  ('Block B', '1', 'B101')
on conflict do nothing;

with r(report_id, title, description, category, building, floor, room_code, status) as (
  values
    ('00000000-0000-4000-8000-00000000d001'::uuid, 'Aircon airflow is small', 'Airflow is very weak.', 'Air-cond', 'Block B', '2', 'H205', 'resolved'),
    ('00000000-0000-4000-8000-00000000d002'::uuid, 'Fix pipe leak', 'Pipe under the sink is leaking.', 'Plumbing', 'Library', '2', null, 'in_progress'),
    ('00000000-0000-4000-8000-00000000d003'::uuid, 'Replace light tube', 'LED tube has burned out.', 'Electrical', 'Block A', '1', 'A102', 'in_progress'),
    ('00000000-0000-4000-8000-00000000d004'::uuid, 'Replace fan motor', 'Fan does not spin.', 'Electrical', 'Block D', '2', 'D205', 'in_progress'),
    ('00000000-0000-4000-8000-00000000d005'::uuid, 'Fix door hinge', 'Door hinge is loose.', 'Furniture', 'Block B', '1', 'B101', 'in_progress'),
    ('00000000-0000-4000-8000-00000000d006'::uuid, 'Aircon dripping water', 'Water drips onto desks.', 'Air-cond', 'Block B', '2', 'B210', 'in_progress'),
    ('00000000-0000-4000-8000-00000000d007'::uuid, 'Wobbly chair', 'Chair leg is loose.', 'Furniture', 'Block A', '1', 'A102', 'in_progress'),
    ('00000000-0000-4000-8000-00000000d008'::uuid, 'Broken ceiling fan', 'Fan wobbles and grinds.', 'Electrical', 'Block D', '2', 'D201', 'in_progress'),
    ('00000000-0000-4000-8000-00000000d009'::uuid, 'Socket sparks', 'Wall socket sparks when used.', 'Electrical', 'Block A', '1', 'A102', 'in_progress')
)
insert into reports (report_id, reporter_id, category_id, venue_id, title, description, status)
select r.report_id, 'TEST-S1', c.category_id, v.venue_id, r.title, r.description, r.status
from r
join categories c on c.name = r.category
join venues v on v.building = r.building
  and v.floor is not distinct from r.floor
  and v.room_code is not distinct from r.room_code
on conflict do nothing;

insert into tasks (task_id, report_id, created_by, assigned_to, description, priority, status, due_date, completed_at) values
  ('00000000-0000-4000-8000-00000000e001', '00000000-0000-4000-8000-00000000d001', 'TEST-A1', 'TEST-M1', 'Clean both filters.', 'medium', 'completed', now() - interval '3 days', now()),
  ('00000000-0000-4000-8000-00000000e002', '00000000-0000-4000-8000-00000000d002', 'TEST-A1', 'TEST-M1', 'Check the joint after fixing.', 'high', 'rework', now() + interval '2 days', null),
  ('00000000-0000-4000-8000-00000000e003', '00000000-0000-4000-8000-00000000d003', 'TEST-A1', 'TEST-M1', 'Bring 2 spare T8 tubes.', 'medium', 'assigned', now() - interval '1 day', null),
  ('00000000-0000-4000-8000-00000000e004', '00000000-0000-4000-8000-00000000d004', 'TEST-A1', 'TEST-M1', 'Replace the motor if needed.', 'medium', 'assigned', now() + interval '5 days', null),
  ('00000000-0000-4000-8000-00000000e005', '00000000-0000-4000-8000-00000000d005', 'TEST-A1', 'TEST-M1', null, 'low', 'pending_review', now() + interval '4 days', null),
  ('00000000-0000-4000-8000-00000000e006', '00000000-0000-4000-8000-00000000d006', 'TEST-A1', null, 'Check the drain pipe.', 'high', 'open', now() + interval '3 days', null),
  ('00000000-0000-4000-8000-00000000e007', '00000000-0000-4000-8000-00000000d007', 'TEST-A1', null, null, 'medium', 'open', now() + interval '6 days', null),
  ('00000000-0000-4000-8000-00000000e008', '00000000-0000-4000-8000-00000000d008', 'TEST-A1', null, 'Repair if possible. Replace if unfixable.', 'medium', 'open', now() + interval '7 days', null),
  ('00000000-0000-4000-8000-00000000e009', '00000000-0000-4000-8000-00000000d009', 'TEST-A1', 'TEST-M1', 'Turn off the breaker first.', 'high', 'overdue', now() - interval '2 days', null)
on conflict do nothing;
