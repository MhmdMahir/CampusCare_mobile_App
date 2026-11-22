import 'package:campus_care_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map/flutter_map.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter.ttf'))).load();
  });

  testWidgets('Finds a block and opens its filtered reports', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 31, bottom: 10);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Campus Issue Map'), findsOneWidget);
    for (final label in [
      'Block A, 3 reports',
      'Block B, 2 reports',
      'Block D, 4 reports',
      'Block H, 1 report',
    ]) {
      expect(find.bySemanticsLabel(label).hitTestable(), findsOneWidget);
    }

    await tester.enterText(find.byType(TextField), 'block d');
    await tester.tap(find.text('In progress'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Block A, 3 reports'), findsNothing);
    final pin = find.bySemanticsLabel('Block D, 2 reports');
    await tester.tap(pin);
    await tester.pumpAndSettle();

    expect(find.text('Blocked drain'), findsOneWidget);
    expect(find.text('Loose floor tile'), findsOneWidget);
    expect(find.text('Broken walkway light'), findsNothing);
  });

  testWidgets('Centers the map on a searched landmark and supports panning', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    final map = tester
        .widget<FlutterMap>(find.byType(FlutterMap))
        .mapController!;
    final initialCenter = map.camera.center;
    await tester.enterText(find.byType(TextField), 'walkway');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(map.camera.center, isNot(initialCenter));
    expect(
      find.text('Search to center the map on Main Walkway'),
      findsOneWidget,
    );

    final landmarkCenter = map.camera.center;
    await tester.dragFrom(const Offset(200, 480), const Offset(-70, -70));
    await tester.pumpAndSettle();
    expect(map.camera.center, isNot(landmarkCenter));
  });
}
