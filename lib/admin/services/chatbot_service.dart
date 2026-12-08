import 'package:supabase_flutter/supabase_flutter.dart';

typedef ChatReply = ({String text, List<Map<String, dynamic>> widgets});

ChatReply _textOnly(String text) => (text: text, widgets: const []);

class ChatService {
  Future<ChatReply> send(String text) async {
    try {
      final res = await Supabase.instance.client.functions.invoke(
        'chat',
        body: {'message': text},
      );
      final data = res.data as Map<String, dynamic>;
      final widgets = (data['widgets'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      return (text: data['reply'] as String, widgets: widgets);
    } on FunctionException catch (e) {
      return _textOnly(switch (e.status) {
        403 => 'The assistant is only available for admins.',
        401 => 'Please sign in again.',
        _ => 'AI unavailable, try again.',
      });
    } catch (_) {
      return _textOnly('No connection. The assistant needs internet.');
    }
  }
}
