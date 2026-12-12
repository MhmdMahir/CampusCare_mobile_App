import 'package:flutter/foundation.dart';

import '../services/chatbot_service.dart';

typedef ChatMessage = ({
  bool fromUser,
  String text,
  List<Map<String, dynamic>> widgets,
});

class ChatViewModel extends ChangeNotifier {
  ChatViewModel([Future<ChatReply> Function(String)? send])
    : _send = send ?? ChatService().send;

  final Future<ChatReply> Function(String) _send;
  final messages = <ChatMessage>[];
  bool waiting = false;
  bool _disposed = false;

  bool canSend(String raw) => raw.trim().isNotEmpty && !waiting;

  Future<void> send(String raw) async {
    if (!canSend(raw)) return;
    messages.add((fromUser: true, text: raw.trim(), widgets: const []));
    waiting = true;
    notifyListeners();
    final reply = await _send(raw.trim());
    if (_disposed) return;
    messages.add((fromUser: false, text: reply.text, widgets: reply.widgets));
    waiting = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
