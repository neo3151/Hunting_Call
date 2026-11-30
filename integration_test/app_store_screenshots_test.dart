import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:outcall/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('App Store screenshots', (tester) async {
    FlutterError.onError = (d) => debugPrint('Caught: ${d.exception}');

    Future<void> settle([int seconds = 2]) async {
      for (var i = 0; i < seconds * 4; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    Future<void> snap(String name) async {
      await settle(2);
      debugPrint('SNAP:$name');
      await Future<void>.delayed(const Duration(seconds: 4));
      await settle(1);
    }

    bool has(String text) => find.text(text).evaluate().isNotEmpty;

    Future<void> tapText(String text) async {
      final f = find.text(text);
      if (f.evaluate().isNotEmpty) {
        await tester.tap(f.first, warnIfMissed: false);
        await settle(3);
      } else {
        debugPrint('MISSING:$text');
      }
    }

    void dumpTexts(String tag) {
      final texts = find
          .byType(Text)
          .evaluate()
          .map((e) => (e.widget as Text).data)
          .whereType<String>()
          .take(30)
          .toList();
      debugPrint('DBG $tag texts=${texts.join('|')}');
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications_enabled', false);

    app.main();
    var onboardingSnapped = false;
    for (var i = 0; i < 40; i++) {
      await settle(1);
      if (has('NEW HUNTER PROFILE') || has('Library')) break;
      if (has('Skip')) {
        if (!onboardingSnapped) {
          await snap('00_onboarding');
          onboardingSnapped = true;
        }
        await tapText('Skip');
      }
    }
    await settle(2);
    dumpTexts('afterStart');

    if (has('NEW HUNTER PROFILE')) {
      await snap('00_login');
      await tapText('NEW HUNTER PROFILE');
      await tester.enterText(find.byType(TextField).first, 'Sam Hunter');
      await settle(1);
      await tapText('Select Date');
      await settle(1);
      await tapText('OK');
      dumpTexts('sheet');
      await tapText('START HUNTING');
      await settle(10);
      dumpTexts('afterProfile');
    }

    for (var i = 0; i < 3; i++) {
      for (final t in [
        'Skip',
        'SKIP',
        'GOT IT',
        'Got it',
        'Not now',
        'NOT NOW',
        'Maybe later',
        'Close'
      ]) {
        if (has(t)) await tapText(t);
      }
    }

    await snap('01_home');
    dumpTexts('home');
    await tapText('Library');
    await snap('02_library');
    await tapText('Practice');
    await snap('03_practice');
    await tapText('Progress');
    await snap('04_progress');
    await tapText('Profile');
    await snap('05_profile');

    if (has('VIEW')) {
      await tapText('VIEW');
      await settle(4);
      await snap('06_paywall');
    }
    debugPrint('SNAP_DONE');
  });
}
