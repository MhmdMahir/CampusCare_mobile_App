import 'dart:async';

import 'package:campus_care_app/admin/services/chatbot_service.dart';
import 'package:campus_care_app/admin/widgets/chat_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ChatReply reply(String text, [List<Map<String, dynamic>> widgets = const []]) =>
    (text: text, widgets: widgets);

Widget host(Future<ChatReply> Function(String) send) => MaterialApp(
  home: Scaffold(body: ChatPanel(send: send)),
);

void main() {
  testWidgets('sends a question and shows both bubbles', (tester) async {
    await tester.pumpWidget(
      host((q) async => reply('There are 3 overdue tasks.')),
    );
    await tester.enterText(find.byType(TextField), 'what is overdue?');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(find.text('what is overdue?'), findsOneWidget);
    expect(find.text('There are 3 overdue tasks.'), findsOneWidget);
  });

  testWidgets('empty input does not send', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      host((q) async {
        calls++;
        return reply('');
      }),
    );
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump();
    expect(calls, 0);
  });

  testWidgets('send is disabled while waiting', (tester) async {
    var calls = 0;
    final pending = Completer<ChatReply>();
    await tester.pumpWidget(
      host((q) {
        calls++;
        return pending.future;
      }),
    );
    await tester.enterText(find.byType(TextField), 'one');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'two');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump();
    expect(calls, 1);
    pending.complete(reply('done'));
    await tester.pumpAndSettle();
    expect(find.text('done'), findsOneWidget);
  });

  testWidgets('renders task cards from the reply and ignores unknown types', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        (q) async => reply('One task is overdue.', [
          {
            'type': 'task_card',
            'title': 'Fix AC',
            'assignee': 'Kumar',
            'due_date': '2026-11-20T00:00:00.000',
            'status': 'open',
          },
          {'type': 'mystery'},
        ]),
      ),
    );
    await tester.enterText(find.byType(TextField), 'overdue?');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(find.text('One task is overdue.'), findsOneWidget);
    expect(find.text('Fix AC'), findsOneWidget);
    expect(find.text('Kumar · due 2026-11-20'), findsOneWidget);
  });
}
