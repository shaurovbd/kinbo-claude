import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/features/splash/presentation/splash_gate.dart';
import 'package:kinbo/features/splash/presentation/splash_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Widget gate(
    Future<SharedPreferences> Function() bootstrap, {
    String language = 'en',
    VoidCallback? onReadyToPaint,
  }) =>
      SplashGate(
        bootstrap: bootstrap,
        language: () async => language,
        onReadyToPaint: onReadyToPaint,
        timeout: const Duration(seconds: 5),
        builder: (_) => const Directionality(textDirection: TextDirection.ltr, child: Text('app')),
      );

  /// The splash animates for ever, so pumpAndSettle would never return.
  Future<void> run(WidgetTester tester, Duration total) async {
    for (var t = Duration.zero; t < total; t += const Duration(milliseconds: 50)) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('shows the splash, then the app', (tester) async {
    var painted = 0;
    await tester.pumpWidget(gate(() async => prefs, onReadyToPaint: () => painted++));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('app'), findsNothing);
    await run(tester, const Duration(seconds: 4));
    expect(find.text('app'), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
    expect(painted, 1);
  });

  testWidgets('a failed start offers a retry that works', (tester) async {
    var calls = 0;
    await tester.pumpWidget(gate(() async {
      calls++;
      if (calls == 1) throw StateError('no Firebase');
      return prefs;
    }));
    await run(tester, const Duration(seconds: 3));
    expect(find.text('Kinbo could not start.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await run(tester, const Duration(seconds: 2));
    expect(calls, 2);
    expect(find.text('app'), findsOneWidget);
  });

  testWidgets('a hanging start shows the retry; a late finish still opens the app', (tester) async {
    final slow = Completer<SharedPreferences>();
    await tester.pumpWidget(gate(() => slow.future, language: 'bn'));
    await run(tester, const Duration(seconds: 6));
    expect(find.text('অ্যাপ চালু করা যায়নি।'), findsOneWidget);
    slow.complete(prefs);
    await run(tester, const Duration(seconds: 2));
    expect(find.text('app'), findsOneWidget);
  });

  for (final size in const [Size(320, 568), Size(360, 640), Size(412, 915), Size(800, 1280), Size(800, 360)]) {
    testWidgets('lays out without errors at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(gate(() => Completer<SharedPreferences>().future));
      await run(tester, const Duration(seconds: 6));
      expect(tester.takeException(), isNull);
      expect(find.text('Try again'), findsOneWidget);
    });
  }
}
