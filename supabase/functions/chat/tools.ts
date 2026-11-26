import type { SupabaseClient } from 'jsr:@supabase/supabase-js@2';

export const REPORT_STATUS = ['pending', 'inProgress', 'resolved', 'invalid'];
export const TASK_STATUS = ['open', 'inProgress', 'pendingReview', 'rework', 'completed'];

const REPORT_COLS = 'id, title, venue, room, category, reported_by, submitted_at, status, description, reject_reason';
const TASK_COLS = 'id, title, report_id, assignee, due_date, priority, status, instructions, reject_reason, reports(title, venue, room)';

export type Tool = {
  type: 'function';
  function: { name: string; description: string; parameters: { type: 'object'; properties: Record<string, unknown> } };
};

export type Workload = {
  assignee: string;
  overdue: number;
  open: number;
  inProgress: number;
  pendingReview: number;
  rework: number;
  completed: number;
};

const limitParam = { type: 'integer', description: 'Max rows, 1 to 50. Default 10.' };
const reportStatus = { type: 'string', enum: REPORT_STATUS };
const taskStatus = { type: 'string', enum: TASK_STATUS };

const tool = (name: string, description: string, properties: Record<string, unknown> = {}): Tool => ({
  type: 'function',
  function: { name, description, parameters: { type: 'object', properties } },
});

const ADMIN_TOOLS: Tool[] = [
  tool('count_reports', 'Number of facility reports, optionally filtered by status.', { status: reportStatus }),
  tool('list_reports', 'Newest facility reports first, with title, venue, room, category, reporter, status and description.', { status: reportStatus, limit: limitParam }),
  tool('count_tasks', 'Number of maintenance tasks, optionally filtered by status.', { status: taskStatus }),
  tool('list_tasks', 'Maintenance tasks by earliest due date, with assignee, priority, status and the linked report.', { status: taskStatus, limit: limitParam }),
  tool('list_venues', 'All campus venues with description and coordinates.'),
  tool('overdue_tasks', 'Tasks past their due date that are not completed, earliest due first.', { limit: limitParam }),
  tool('staff_workload', 'Task counts per assignee by status plus how many are overdue. Use for questions about who is behind or busy.'),
];

export function toolsFor(role: string | null): Tool[] {
  return role === 'admin' ? ADMIN_TOOLS : [];
}

export function clampLimit(n: unknown): number {
  const v = typeof n === 'number' ? n : Number(n);
  if (n === undefined || n === null || Number.isNaN(v)) return 10;
  return Math.min(50, Math.max(1, Math.trunc(v)));
}

export function parseArgs(raw: string | undefined): Record<string, unknown> {
  if (!raw) return {};
  try {
    const v = JSON.parse(raw);
    return v && typeof v === 'object' && !Array.isArray(v) ? v : {};
  } catch {
    return {};
  }
}

export function isOverdue(t: { status: string; due_date: string }, now: Date): boolean {
  return t.status !== 'completed' && new Date(t.due_date) < now;
}

export function workload(rows: { assignee: string | null; status: string; due_date: string }[], now: Date): Workload[] {
  const by = new Map<string, Workload>();
  for (const r of rows) {
    const name = r.assignee ?? 'Unassigned';
    const w = by.get(name) ?? { assignee: name, overdue: 0, open: 0, inProgress: 0, pendingReview: 0, rework: 0, completed: 0 };
    if (TASK_STATUS.includes(r.status)) w[r.status as Exclude<keyof Workload, 'assignee' | 'overdue'>]++;
    if (isOverdue(r, now)) w.overdue++;
    by.set(name, w);
  }
  return [...by.values()].sort((a, b) => b.overdue - a.overdue || b.inProgress - a.inProgress);
}

const pick = (v: unknown, allowed: string[]) => (typeof v === 'string' && allowed.includes(v) ? v : undefined);

async function count(sb: SupabaseClient<any, any, any>, table: string, status: string | undefined) {
  let q = sb.from(table).select('*', { count: 'exact', head: true });
  if (status) q = q.eq('status', status);
  const { count, error } = await q;
  return error ? { error: error.message } : { count: count ?? 0 };
}

async function rows(q: PromiseLike<{ data: unknown; error: { message: string } | null }>) {
  const { data, error } = await q;
  return error ? { error: error.message } : data ?? [];
}

export async function runTool(sb: SupabaseClient<any, any, any>, name: string, args: Record<string, unknown>, now: Date): Promise<unknown> {
  try {
    const limit = clampLimit(args.limit);
    switch (name) {
      case 'count_reports':
        return await count(sb, 'reports', pick(args.status, REPORT_STATUS));
      case 'count_tasks':
        return await count(sb, 'tasks', pick(args.status, TASK_STATUS));
      case 'list_reports': {
        let q = sb.from('reports').select(REPORT_COLS).order('submitted_at', { ascending: false }).limit(limit);
        const s = pick(args.status, REPORT_STATUS);
        if (s) q = q.eq('status', s);
        return await rows(q);
      }
      case 'list_tasks': {
        let q = sb.from('tasks').select(TASK_COLS).order('due_date', { ascending: true }).limit(limit);
        const s = pick(args.status, TASK_STATUS);
        if (s) q = q.eq('status', s);
        return await rows(q);
      }
      case 'list_venues':
        return await rows(sb.from('venues').select('name, description, latitude, longitude').order('name'));
      case 'overdue_tasks':
        return await rows(
          sb.from('tasks').select(TASK_COLS).lt('due_date', now.toISOString()).neq('status', 'completed').order('due_date', { ascending: true }).limit(limit),
        );
      case 'staff_workload': {
        const { data, error } = await sb.from('tasks').select('assignee, status, due_date').limit(1000);
        return error ? { error: error.message } : workload(data ?? [], now);
      }
      default:
        return { error: `unknown tool ${name}` };
    }
  } catch (e) {
    return { error: e instanceof Error ? e.message : String(e) };
  }
}
