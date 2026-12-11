import 'package:flutter/material.dart';

import '../services/chatbot_service.dart';
import 'widgets.dart';

class ChatPanel extends StatefulWidget {
  const ChatPanel({super.key, this.send});

  final Future<ChatReply> Function(String)? send;

  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  static const _suggestions = [
    'Which place has the most reports, and what should we do?',
    'Which issue type is most common?',
    "What's overdue?",
    'Who has the most tasks in progress?',
  ];

  final _input = TextEditingController();
  final _messages =
      <({bool fromUser, String text, List<Map<String, dynamic>> widgets})>[];
  bool _waiting = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || _waiting) return;
    _input.clear();
    setState(() {
      _messages.add((fromUser: true, text: text, widgets: const []));
      _waiting = true;
    });
    final reply = await (widget.send ?? ChatService().send)(text);
    if (!mounted) return;
    setState(() {
      _messages.add((
        fromUser: false,
        text: reply.text,
        widgets: reply.widgets,
      ));
      _waiting = false;
    });
  }

  void _close() => Navigator.maybePop(context);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [scheme.primaryContainer, scheme.surface],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(icon: const Icon(Icons.close), onPressed: _close),
                  Expanded(
                    child: Text(
                      'Campus Care AI',
                      textAlign: TextAlign.center,
                      style: text.titleMedium,
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
              OnlineOnly(
                builder: (context, online) => online
                    ? const SizedBox.shrink()
                    : Material(
                        color: scheme.errorContainer,
                        child: SizedBox(
                          width: double.infinity,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'You’re offline. The assistant needs internet.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: scheme.onErrorContainer),
                            ),
                          ),
                        ),
                      ),
              ),
              Expanded(
                child: _messages.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              Text(
                                'How can I help you?',
                                style: text.headlineSmall,
                              ),
                              const SizedBox(height: 20),
                              OnlineOnly(
                                builder: (context, online) => Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final s in _suggestions)
                                      ActionChip(
                                        label: Text(s),
                                        onPressed: online
                                            ? () => _send(s)
                                            : null,
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView(
                        reverse: true,
                        padding: const EdgeInsets.all(16),
                        children: [
                          for (final m in _messages.reversed) ...[
                            for (final w in m.widgets.reversed) _card(w),
                            _bubble(m.fromUser, m.text, scheme),
                          ],
                        ],
                      ),
              ),
              if (_waiting) const LinearProgressIndicator(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                child: OnlineOnly(
                  builder: (context, online) => Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _input,
                          enabled: online,
                          textInputAction: TextInputAction.send,
                          onSubmitted: _send,
                          decoration: InputDecoration(
                            hintText: online
                                ? 'Ask about reports, tasks, staff…'
                                : 'Offline',
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.send),
                        onPressed: _waiting || !online
                            ? null
                            : () => _send(_input.text),
                      ),
                    ],
                  ),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _close,
                onVerticalDragEnd: (d) {
                  if ((d.primaryVelocity ?? 0) < 0) _close();
                },
                child: const SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: Icon(Icons.keyboard_arrow_up),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _day(Object? iso) => '$iso'.split('T').first;

  Widget _card(Map<String, dynamic> w) {
    switch (w['type']) {
      case 'task_card':
        return Card(
          child: ListTile(
            title: Text('${w['title']}'),
            subtitle: Text(
              '${w['assignee'] ?? 'Unassigned'} · due ${_day(w['due_date'])}',
            ),
            trailing: Text('${w['status']}'),
          ),
        );
      case 'report_card':
        return Card(
          child: ListTile(
            title: Text('${w['title']}'),
            subtitle: Text('${w['venue']} ${w['room'] ?? ''}'.trim()),
            trailing: Text('${w['status']}'),
          ),
        );
      case 'venue_card':
        return Card(
          child: ListTile(
            title: Text('${w['name']}'),
            subtitle: Text('${w['description'] ?? ''}'),
          ),
        );
      case 'workload_row':
        return Card(
          child: ListTile(
            title: Text('${w['assignee']}'),
            subtitle: Text(
              '${w['overdue']} overdue · ${w['inProgress']} in progress',
            ),
          ),
        );
      case 'hotspot_row':
        return Card(
          child: ListTile(
            title: Text(
              [w['venue'], w['category']].whereType<String>().join(' · '),
            ),
            trailing: Text('${w['count']}'),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _bubble(bool fromUser, String text, ColorScheme scheme) => Align(
    alignment: fromUser ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      constraints: const BoxConstraints(maxWidth: 300),
      decoration: BoxDecoration(
        color: fromUser
            ? scheme.primaryContainer
            : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(text),
    ),
  );
}
