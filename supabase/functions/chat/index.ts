import { createClient } from 'jsr:@supabase/supabase-js@2';
import { parseArgs, runTool, toolsFor } from './tools.ts';

const SCHEMA = 'zhenyu-dev-test';
const MAX_ROUNDS = 5;

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

const systemPrompt = (today: string) =>
  `You are the Campus Care admin assistant. Answer questions about facility reports, maintenance tasks, venues and staff workload. Always use the tools for any fact or number and never guess. If a tool returns nothing, say so. When asked who is behind or slacking, rank staff by overdue tasks, then by tasks still in progress, and state only the numbers without judging people. Today is ${today}. Keep answers short and use plain text lists.`;

type ToolCall = { id: string; function: { name: string; arguments?: string } };
type Message = { role: string; content: string | null; tool_calls?: ToolCall[]; tool_call_id?: string };

Deno.serve(async (req) => {
  const sb = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_ANON_KEY')!, {
    global: { headers: { Authorization: req.headers.get('Authorization') ?? '' } },
    db: { schema: SCHEMA },
  });

  const { data: { user } } = await sb.auth.getUser();
  if (!user?.email) return json(401, { error: 'unauthorized' });

  const { data: me } = await sb.from('users').select('role').eq('email', user.email).maybeSingle();
  const role = (me?.role as string | undefined) ?? null;
  if (role !== 'admin') return json(403, { error: 'not_admin' });

  const body = await req.json().catch(() => ({}));
  const text = typeof body?.message === 'string' ? body.message.trim() : '';
  if (text.length < 1 || text.length > 1000) return json(400, { error: 'bad_message' });

  const now = new Date();
  const messages: Message[] = [
    { role: 'system', content: systemPrompt(now.toISOString().slice(0, 10)) },
    { role: 'user', content: text },
  ];

  for (let round = 0; round < MAX_ROUNDS; round++) {
    const res = await fetch('https://openrouter.ai/api/v1/chat/completions', {
      method: 'POST',
      headers: { Authorization: `Bearer ${Deno.env.get('OPENROUTER_KEY')}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        model: Deno.env.get('OPENROUTER_MODEL') ?? 'z-ai/glm-5.3-flash',
        provider: { order: ['open-inference', 'wafer'], allow_fallbacks: false },
        max_tokens: 800,
        messages,
        tools: toolsFor(role),
      }),
    }).catch((e) => e as Error);

    if (res instanceof Error || !res.ok) {
      console.error(res instanceof Error ? res.message : await res.text());
      return json(502, { error: 'ai_unavailable' });
    }

    const msg: Message | undefined = (await res.json())?.choices?.[0]?.message;
    if (!msg) return json(502, { error: 'ai_unavailable' });
    if (!msg.tool_calls?.length) return json(200, { reply: msg.content ?? '' });

    messages.push({ role: 'assistant', content: msg.content ?? null, tool_calls: msg.tool_calls });
    for (const call of msg.tool_calls) {
      const result = await runTool(sb, call.function.name, parseArgs(call.function.arguments), now);
      messages.push({ role: 'tool', tool_call_id: call.id, content: JSON.stringify(result) });
    }
  }

  return json(200, { reply: 'That took too many steps. Try a simpler question.' });
});
