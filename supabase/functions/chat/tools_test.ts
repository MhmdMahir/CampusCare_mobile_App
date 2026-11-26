import { assertEquals } from 'jsr:@std/assert';
import { clampLimit, isOverdue, parseArgs, toolsFor, workload } from './tools.ts';

const now = new Date('2026-11-26T12:00:00Z');

Deno.test('toolsFor gives admins all seven tools and others none', () => {
  assertEquals(toolsFor('admin').map((t) => t.function.name).sort(), [
    'count_reports', 'count_tasks', 'list_reports', 'list_tasks', 'list_venues', 'overdue_tasks', 'staff_workload',
  ]);
  assertEquals(toolsFor('student'), []);
  assertEquals(toolsFor(null), []);
});

Deno.test('clampLimit', () => {
  assertEquals(clampLimit(undefined), 10);
  assertEquals(clampLimit(500), 50);
  assertEquals(clampLimit(0), 1);
  assertEquals(clampLimit('abc'), 10);
});

Deno.test('parseArgs survives bad JSON', () => {
  assertEquals(parseArgs('{"status":"open"}'), { status: 'open' });
  assertEquals(parseArgs('not json'), {});
  assertEquals(parseArgs(undefined), {});
});

Deno.test('isOverdue', () => {
  assertEquals(isOverdue({ status: 'inProgress', due_date: '2026-11-25T00:00:00Z' }, now), true);
  assertEquals(isOverdue({ status: 'completed', due_date: '2026-11-25T00:00:00Z' }, now), false);
  assertEquals(isOverdue({ status: 'open', due_date: '2026-11-27T00:00:00Z' }, now), false);
});

Deno.test('workload groups by assignee, sorts by overdue then inProgress', () => {
  const rows = [
    { assignee: 'Kumar', status: 'inProgress', due_date: '2026-11-20T00:00:00Z' },
    { assignee: 'Kumar', status: 'completed', due_date: '2026-11-20T00:00:00Z' },
    { assignee: 'Aisyah', status: 'inProgress', due_date: '2026-12-01T00:00:00Z' },
    { assignee: 'Aisyah', status: 'inProgress', due_date: '2026-12-02T00:00:00Z' },
    { assignee: null, status: 'open', due_date: '2026-12-05T00:00:00Z' },
  ];
  const w = workload(rows, now);
  assertEquals(w.map((x) => x.assignee), ['Kumar', 'Aisyah', 'Unassigned']);
  assertEquals(w[0], { assignee: 'Kumar', overdue: 1, open: 0, inProgress: 1, pendingReview: 0, rework: 0, completed: 1 });
  assertEquals(w[1].inProgress, 2);
  assertEquals(workload([], now), []);
});
