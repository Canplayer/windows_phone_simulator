import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:windows_phone_simulator/app_registry.dart';
import 'package:windows_phone_simulator/apps/phone/phone.dart';
import 'package:windows_phone_simulator/apps/theme_demo/theme_demo.dart';
import 'package:windows_phone_simulator/launcher.dart';
import 'package:windows_phone_simulator/main.dart' as app;
import 'package:windows_phone_simulator/splashscreen_page.dart';

void main() {
  testWidgets('Android simulator boots, opens Phone, and returns from it', (
    tester,
  ) async {
    addTearDown(AppRegistry().clear);
    // Photos is pinned and its Cycle animation repeats indefinitely.
    Future<void> finishTransition() async {
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    app.main();
    await tester.pump();
    expect(find.byType(Splashscreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await finishTransition();
    expect(find.byType(LauncherPage), findsOneWidget);
    expect(
      AppRegistry().apps.singleWhere((app) => app.name == 'Theme demo').page,
      isA<ThemeDemoPage>(),
    );
    await tester.tap(
      find.byWidget(
        AppRegistry().apps.singleWhere((a) => a.id == 'com.ms.phone').tile,
      ),
    );
    await finishTransition();
    expect(find.byType(PhoneApp), findsOneWidget);
    expect(find.text('history'), findsOneWidget);
    final back = find.bySemanticsLabel('Back');
    expect(back, findsOneWidget);
    await tester.tapAt(const Offset(22, 24));
    await finishTransition();
    expect(find.byType(PhoneApp), findsNothing);
    expect(find.byType(LauncherPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));
}
