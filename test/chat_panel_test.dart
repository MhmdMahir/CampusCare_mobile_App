import 'dart:async';

import 'package:campus_care_app/shared/widgets/chat_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(Future<String> Function(String) send) => MaterialApp(
  home: Scaffold(body: ChatPanel(send: send)),
);

void main() {
  testWidgets('sends a question and shows both bubbles', (tester) async {
    await tester.pumpWidget(host((q) async => 'There are 3 overdue tasks.'));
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
        return '';
      }),
    );
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump();
    expect(calls, 0);
  });

  testWidgets('send is disabled while waiting', (tester) async {
    var calls = 0;
    final pending = Completer<String>();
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
    pending.complete('done');
    await tester.pumpAndSettle();
    expect(find.text('done'), findsOneWidget);
  });
}
