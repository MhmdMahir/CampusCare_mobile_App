import 'package:flutter/material.dart';

import '../../admin/services/chatbot_service.dart';

class ChatPanel extends StatefulWidget {
  const ChatPanel({super.key, this.send});

  final Future<String> Function(String)? send;

  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  static const _suggestions = [
    "What's overdue?",
    'Who has the most tasks in progress?',
    'How many reports are pending?',
  ];

  final _input = TextEditingController();
  final _messages = <({bool fromUser, String text})>[];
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
      _messages.add((fromUser: true, text: text));
      _waiting = true;
    });
    final reply = await (widget.send ?? ChatService().send)(text);
    if (!mounted) return;
    setState(() {
      _messages.add((fromUser: false, text: reply));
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
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final s in _suggestions)
                                    ActionChip(
                                      label: Text(s),
                                      onPressed: () => _send(s),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView(
                        reverse: true,
                        padding: const EdgeInsets.all(16),
                        children: [
                          for (final m in _messages.reversed)
                            _bubble(m.fromUser, m.text, scheme),
                        ],
                      ),
              ),
              if (_waiting) const LinearProgressIndicator(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        textInputAction: TextInputAction.send,
                        onSubmitted: _send,
                        decoration: const InputDecoration(
                          hintText: 'Ask about reports, tasks, staff…',
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.send),
                      onPressed: _waiting ? null : () => _send(_input.text),
                    ),
                  ],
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
