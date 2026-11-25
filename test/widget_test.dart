import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_care_app/main.dart';
import 'package:campus_care_app/screens/admin/all_reports_screen.dart';
import 'package:campus_care_app/screens/admin/confirmation_list_screen.dart';
import 'package:campus_care_app/screens/admin/create_account_result_screen.dart';
import 'package:campus_care_app/screens/admin/venue_form_screen.dart';

Widget _app(Widget home) => MaterialApp(home: home);

void main() {
  testWidgets('login → every tab renders', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Good morning, Admin'), findsOneWidget);

    for (final (tab, expected) in [
      ('Review', 'Broken ceiling fan'),
      ('Account', 'Lim Wei Jie'),
      ('Manage', 'Electrical'),
      ('Profile', 'Facilities Management'),
    ]) {
      await tester.tap(find.widgetWithText(NavigationDestination, tab));
      await tester.pumpAndSettle();
      expect(find.text(expected), findsWidgets, reason: tab);
    }
  });

  testWidgets('review report → reject form, review task → complete dialog', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, 'Review'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Broken ceiling fan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    expect(find.text('Submit rejection'), findsOneWidget);
    await tester.tap(find.text('Submit rejection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text('Approve & create task'), findsOneWidget);
    await tester.tap(find.text('Approve & create task'));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Tasks ('));
    await tester.pumpAndSettle();
    await tester.tap(find.text('T-0086 · Fix pipe leak'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text('Mark task as completed?'), findsOneWidget);
  });

  testWidgets('all reports filter chips filter the list', (tester) async {
    await tester.pumpWidget(_app(const AllReportsScreen()));
    expect(find.text('Projector not working'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Pending'));
    await tester.pump();
    expect(find.text('Projector not working'), findsNothing);
    expect(find.text('Broken ceiling fan'), findsOneWidget);
  });

  testWidgets('confirmation errors filter + result success/failure', (tester) async {
    await tester.pumpWidget(_app(const ConfirmationListScreen()));
    await tester.tap(find.text('Errors (2)'));
    await tester.pump();
    expect(find.text('Ravi Kumar'), findsNothing);
    expect(find.text('Lee Xin Yi'), findsOneWidget);

    await tester.pumpWidget(_app(const CreateAccountResultScreen()));
    expect(find.text('Creating accounts…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('22 accounts created'), findsOneWidget);

    await tester.pumpWidget(_app(const CreateAccountResultScreen(key: ValueKey('f'), simulateFailure: true)));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Couldn’t create accounts'), findsOneWidget);
  });

  testWidgets('venue form renders map', (tester) async {
    await tester.pumpWidget(_app(const VenueFormScreen()));
    expect(find.text('Tap the map to drop a pin'), findsOneWidget);
  });
}
