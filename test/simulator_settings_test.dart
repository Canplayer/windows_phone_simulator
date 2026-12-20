import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metro_ui/app.dart';
import 'package:metro_ui/metro_theme_extensions.dart';
import 'package:metro_ui/widgets/list_picker.dart';
import 'package:metro_ui/widgets/toggle_switch.dart';
import 'package:windows_phone_simulator/app_registry.dart';
import 'package:windows_phone_simulator/apps/settings/settings_page.dart';
import 'package:windows_phone_simulator/main.dart';
import 'package:windows_phone_simulator/start_menu.dart';

void main() {
  testWidgets('Settings updates the running simulator and keeps its route', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(480, 920));
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(() async {
      AppRegistry().clear();
      dispatcher.clearPlatformBrightnessTestValue();
      dispatcher.clearAccessibilityFeaturesTestValue();
      await tester.binding.setSurfaceSize(null);
    });
    SettingsPage.register();
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('All apps'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    final page = find.byType(SettingsPage);
    expect(page, findsOneWidget);
    final route = ModalRoute.of(tester.element(page));

    ToggleSwitch control(String label) => tester.widget<ToggleSwitch>(
      find.byWidgetPredicate((w) => w is ToggleSwitch && w.label == label),
    );
    MetroApp root() => tester.widget<MetroApp>(find.byType(MetroApp));
    Future<void> toggle(String label, bool value) async {
      control(label).onChanged!(value);
      await tester.pumpAndSettle();
    }

    Future<void> select<T>(T value) async {
      tester.widget<ListPicker<T>>(find.byType(ListPicker<T>)).onChanged!(
        value,
      );
      await tester.pumpAndSettle();
    }

    const blue = Color(0xff1ba1e2);
    await select(blue);
    await toggle('light theme', true);
    await toggle('high contrast', true);
    expect(Theme.of(tester.element(page)).colorScheme.primary, blue);
    expect(Theme.of(tester.element(page)).brightness, Brightness.light);
    expect(MetroSystemThemeData.of(tester.element(page)).highContrast, isTrue);

    await toggle('follow system', true);
    expect(control('light theme').onChanged, isNull);
    expect(control('high contrast').onChanged, isNull);
    expect(root().themeMode, MetroThemeMode.system);
    expect(root().highContrast, isNull);
    expect(Theme.of(tester.element(page)).brightness, Brightness.dark);
    dispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      highContrast: true,
    );
    await tester.pumpAndSettle();
    expect(MetroSystemThemeData.of(tester.element(page)).highContrast, isTrue);
    await toggle('follow system', false);
    expect(root().themeMode, MetroThemeMode.light);
    expect(root().highContrast, isTrue);

    await select(MetroDesignVersion.wp8);
    await select(6);
    await select(MetroDesignVersion.wp7);
    expect(find.byType(ListPicker<int>), findsNothing);
    await select(MetroDesignVersion.wp81);
    expect(
      tester.widget<ListPicker<int>>(find.byType(ListPicker<int>)).value,
      6,
    );

    await toggle('WVGA mode', false);
    expect(root().useWVGAMode, isFalse);
    expect(ModalRoute.of(tester.element(page)), same(route));

    Navigator.of(tester.element(page)).pop();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.widget<StartMenu>(find.byType(StartMenu)).columns, 6);
  });
}
