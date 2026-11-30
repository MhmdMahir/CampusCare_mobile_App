import 'package:supabase_flutter/supabase_flutter.dart';

class ChatService {
  Future<String> send(String text) async {
    try {
      final res = await Supabase.instance.client.functions.invoke(
        'chat',
        body: {'message': text},
      );
      return res.data['reply'] as String;
    } on FunctionException catch (e) {
      return switch (e.status) {
        403 => 'The assistant is only available for admins.',
        401 => 'Please sign in again.',
        _ => 'AI unavailable, try again.',
      };
    } catch (_) {
      return 'No connection. The assistant needs internet.';
    }
  }
}
