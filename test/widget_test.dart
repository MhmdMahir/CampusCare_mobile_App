import 'package:campus_care_app/shared/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('login: both fields are required and auth must be set up', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.enterText(find.widgetWithText(TextField, 'Email'), 'a@b.com');
    await tester.tap(find.text('Log in'));
    await tester.pump();
    expect(find.text('Enter your password'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'x');
    await tester.tap(find.text('Log in'));
    await tester.pump();
    expect(find.textContaining('Supabase isn’t set up'), findsOneWidget);
  });
}
