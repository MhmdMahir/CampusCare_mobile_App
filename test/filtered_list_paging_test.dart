import 'package:campus_care_app/admin/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(List<int> items) => MaterialApp(
  home: Scaffold(
    body: FilteredList<int>(
      hint: 'Search',
      filters: const ['All'],
      items: items,
      matches: (i, filter, q) => '$i'.contains(q),
      itemBuilder: (context, i) => SizedBox(height: 60, child: Text('row $i')),
    ),
  ),
);

void main() {
  testWidgets('loads 12 rows first and 12 more at the end', (tester) async {
    await tester.pumpWidget(host([for (var i = 0; i < 100; i++) i]));
    expect(find.text('row 11', skipOffstage: false), findsOneWidget);
    expect(find.text('row 12', skipOffstage: false), findsNothing);
    await tester.drag(find.byType(ListView), const Offset(0, -1500));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('row 12', skipOffstage: false), findsOneWidget);
    expect(find.text('row 24', skipOffstage: false), findsNothing);
  });

  testWidgets('searching resets to the first page', (tester) async {
    await tester.pumpWidget(host([for (var i = 0; i < 100; i++) i]));
    await tester.enterText(find.byType(TextField), '5');
    await tester.pump();
    expect(find.text('row 5'), findsOneWidget);
    expect(find.text('row 0'), findsNothing);
  });
}
