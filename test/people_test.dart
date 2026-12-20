import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metro_ui/app.dart';
import 'package:metro_ui/metro_theme_extensions.dart';
import 'package:metro_ui/application_bar.dart';
import 'package:metro_ui/widgets/uix_text.dart';
import 'package:metro_ui/widgets/toggle_switch.dart';
import 'package:windows_phone_simulator/app_registry.dart';
import 'package:windows_phone_simulator/apps/people/people.dart';
import 'package:windows_phone_simulator/start_menu.dart';
import 'package:windows_phone_simulator/launcher.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => UixText.preloadFontMetrics('packages/metro_ui/Segoe WP'));
  Future<void> start(WidgetTester t, {Widget home = const PeopleApp()}) async {
    await t.binding.setSurfaceSize(const Size(384, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(MetroApp(home: home));
    await t.pumpAndSettle();
  }

  Finder command(String label) =>
      find.byWidgetPredicate((w) => w is MetroAppBarButton && w.label == label);
  testWidgets('Only horizontal Panorama drags move the People title', (
    t,
  ) async {
    await start(t);
    double x() => t.getTopLeft(find.text('People').first).dx;
    final startX = x();
    final contact = find.text('Aaron Reed').first;
    final before = t.getTopLeft(contact).dy;
    final finger = await t.startGesture(const Offset(175, 430));
    await finger.moveBy(const Offset(0, -40));
    await t.pump(const Duration(milliseconds: 30));
    await finger.moveBy(const Offset(0, -95));
    await t.pump(const Duration(milliseconds: 30));
    expect(t.getTopLeft(contact).dy, lessThan(before));
    expect(x(), closeTo(startX, .01));
    await finger.up();
    await t.pumpAndSettle();
    expect(x(), closeTo(startX, .01));
    final swipe = await t.startGesture(const Offset(300, 300));
    await swipe.moveBy(const Offset(-40, 0));
    await t.pump();
    await swipe.moveBy(const Offset(-90, 0));
    await t.pump();
    expect(x(), lessThan(startX - 1));
    await swipe.up();
    await t.pumpAndSettle();
  });

  testWidgets('All contacts, filter, profile and return', (t) async {
    await start(t);
    expect(find.text('all'), findsWidgets);
    await t.tap(command('search'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(EditableText), 'alice');
    await t.pumpAndSettle();
    expect(find.text('Aaron Reed'), findsNothing);
    await t.tap(find.text('Alice Chen').first);
    await t.pumpAndSettle();
    expect(find.text('profile'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(EditableText), findsNothing);
  });
  testWidgets('group selector jumps to an enabled letter', (t) async {
    await start(t);
    await t.tap(find.text('a').hitTestable().first);
    await t.pumpAndSettle();
    await t.tap(find.text('e').hitTestable().last);
    await t.pumpAndSettle();
    expect(find.text('Emily Ross').hitTestable(), findsWidgets);
  });
  testWidgets('People cycles through all four custom panes', (t) async {
    await start(t);
    for (final name in ["what's new", 'recent', 'together', 'all']) {
      await t.dragFrom(const Offset(300, 300), const Offset(-260, 0));
      // Recent contacts run independent 16 second idle animations.
      await t.pump();
      await t.pump(const Duration(milliseconds: 900));
      await t.pump(const Duration(milliseconds: 450));
      expect(find.text(name).hitTestable(), findsWidgets);
    }
  });
  Future<void> enterGroup(WidgetTester t, String name) async {
    await start(t);
    await t.dragFrom(const Offset(80, 300), const Offset(260, 0));
    await t.pumpAndSettle();
    if (name != 'Family Room') {
      await t.dragFrom(const Offset(180, 510), const Offset(0, -350));
      await t.pumpAndSettle();
    }
    await t.tap(find.text(name).hitTestable().first);
    await t.pumpAndSettle();
  }

  Future<void> nextPane(WidgetTester t) async {
    await t.dragFrom(const Offset(300, 310), const Offset(-255, 0));
    await t.pumpAndSettle();
  }

  testWidgets('Family Room opens members, chat, calendar, photos and notes', (
    t,
  ) async {
    await enterGroup(t, 'Family Room');
    expect(find.text('members').hitTestable(), findsWidgets);
    await t.tap(find.text('Alice').hitTestable().first);
    await t.pumpAndSettle();
    expect(find.text('profile'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    for (final title in ['chat', 'calendar', 'photos', 'notes']) {
      await nextPane(t);
      expect(find.text(title).hitTestable(), findsWidgets);
      if (title == 'chat') {
        await t.tap(command('chat').hitTestable().first);
        await t.pumpAndSettle();
        await t.enterText(find.byType(EditableText), 'Meet at ten');
        await t.tap(find.text('send').hitTestable().first);
        await t.pumpAndSettle();
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(find.text('Meet at ten').hitTestable(), findsWidgets);
      }
    }
    await t.tap(command('new').hitTestable().first);
    await t.pumpAndSettle();
    await t.enterText(find.byType(EditableText), 'Buy milk');
    await t.tap(find.text('save').hitTestable().first);
    await t.pumpAndSettle();
    expect(find.text('Buy milk').hitTestable(), findsWidgets);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('together').hitTestable(), findsWidgets);
  });
  testWidgets('Family group has its own members, feed and photos', (t) async {
    await enterGroup(t, 'Family');
    expect(find.text('group').hitTestable(), findsWidgets);
    await t.tap(command('members').hitTestable().first);
    await t.pumpAndSettle();
    await t.tap(find.text('save').hitTestable().first);
    await t.pumpAndSettle();
    await nextPane(t);
    expect(find.text('Alice Chen').hitTestable(), findsWidgets);
    await nextPane(t);
    expect(find.text('photos').hitTestable(), findsWidgets);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Family').hitTestable(), findsWidgets);
  });
  testWidgets(
    'Removing all group members and adding one leaves the room intact',
    (t) async {
      await enterGroup(t, 'Family');
      await t.tap(command('members').hitTestable().first);
      await t.pumpAndSettle();
      final enabled = find.byWidgetPredicate(
        (w) => w is ToggleSwitchBase && w.value,
      );
      for (var i = 0; i < 4; i++) {
        await t.ensureVisible(enabled.first);
        await t.pumpAndSettle();
        await t.tap(enabled.first);
        await t.pumpAndSettle();
      }
      await t.tap(find.text('save').hitTestable().first);
      await t.pumpAndSettle();
      await t.tap(find.text('add members').hitTestable().first);
      await t.pumpAndSettle();
      await t.tap(find.byType(ToggleSwitchBase).first);
      await t.pumpAndSettle();
      await t.tap(find.text('save').hitTestable().first);
      await t.pumpAndSettle();
      expect(find.text('Alex').hitTestable(), findsWidgets);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await t.dragFrom(const Offset(130, 240), const Offset(0, 280));
      await t.pumpAndSettle();
      await t.tap(find.text('Family Room').hitTestable().first);
      await t.pumpAndSettle();
      expect(find.text('Alice').hitTestable(), findsWidgets);
    },
  );
  testWidgets('new sample contact can be found in the current session', (
    t,
  ) async {
    await start(t);
    await t.tap(command('new'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(EditableText), 'Sam Green');
    await t.pumpAndSettle();
    await t.tap(find.text('save'));
    await t.pumpAndSettle();
    await t.tap(command('search'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(EditableText), 'sam');
    await t.pumpAndSettle();
    expect(find.text('Sam Green'), findsOneWidget);
  });
  for (final version in MetroDesignVersion.values) {
    testWidgets(
      'People $version narrow light and high contrast, including recent idle',
      (t) async {
        await t.binding.setSurfaceSize(const Size(320, 568));
        addTearDown(() => t.binding.setSurfaceSize(null));
        for (final hc in [false, true]) {
          await t.pumpWidget(
            MetroApp(
              key: ValueKey(hc),
              version: version,
              themeMode: MetroThemeMode.light,
              highContrast: hc,
              home: const PeopleApp(),
            ),
          );
          await t.pumpAndSettle();
          for (int i = 0; i < 3; i++) {
            await t.dragFrom(const Offset(270, 260), const Offset(-230, 0));
            await t.pump();
            await t.pump(const Duration(milliseconds: 1000));
            await t.pump(const Duration(milliseconds: 450));
            if (i == 1) {
              for (int step = 0; step < 18; step++) {
                await t.pump(const Duration(seconds: 1));
              }
            }
            expect(t.takeException(), isNull);
          }
        }
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'People grid preserves transparency in light and high contrast modes',
    (t) async {
      final registry = AppRegistry()..clear();
      addTearDown(registry.clear);
      PeopleApp.register();
      for (final hc in [false, true]) {
        for (final size in [TileSize.medium, TileSize.wide]) {
          await t.pumpWidget(
            MetroApp(
              key: ValueKey((hc, size)),
              themeMode: MetroThemeMode.light,
              highContrast: hc,
              home: Center(child: registry.apps.single.buildTile(size, 6)),
            ),
          );
          final surface = find
              .ancestor(
                of: find.byType(PeopleTile),
                matching: find.byType(ColoredBox),
              )
              .first;
          expect(t.widget<ColoredBox>(surface).color.a, 0);
        }
      }
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'People keeps full-size faces over transparency through flip completion',
    (t) async {
      final registry = AppRegistry()..clear();
      addTearDown(registry.clear);
      PeopleApp.register();
      final app = registry.apps.single;
      await t.pumpWidget(
        MetroApp(home: Center(child: app.buildTile(TileSize.wide, 4))),
      );
      final tile = find.byType(PeopleTile);
      final surface = find
          .ancestor(of: tile, matching: find.byType(ColoredBox))
          .first;
      expect(t.widget<ColoredBox>(surface).color.a, 0);
      final incoming = find.descendant(
        of: tile,
        matching: find.byKey(const ValueKey('people-front')),
      );
      final faces = find.descendant(
        of: incoming,
        matching: find.byType(ColoredBox),
      );
      final size = t.getSize(tile);
      void checkFaces() {
        expect(faces, findsNWidgets(18));
        for (final face in faces.evaluate()) {
          final box = face.renderObject! as RenderBox;
          expect(box.size.width, closeTo(size.width / 6, .01));
          expect(box.size.height, closeTo(size.height / 3, .01));
        }
      }

      checkFaces();
      final outgoing = find.descendant(
        of: tile,
        matching: find.byKey(const ValueKey('people-outgoing')),
      );
      for (var i = 0; i < 41 && outgoing.evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(outgoing, findsOneWidget);
      await t.pump(const Duration(milliseconds: 120));
      checkFaces();
      await t.pump(const Duration(milliseconds: 879));
      final before = faces.evaluate().toList();
      checkFaces();
      await t.pump(const Duration(milliseconds: 1));
      checkFaces();
      expect(faces.evaluate(), orderedEquals(before));
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('People tile resizes, updates and releases its timers', (
    t,
  ) async {
    final registry = AppRegistry()..clear();
    addTearDown(registry.clear);
    PeopleApp.register();
    final app = registry.apps.single;
    expect(app.supportsWide, isTrue);
    for (final count in [4, 6]) {
      for (final size in TileSize.values) {
        await t.pumpWidget(
          MetroApp(home: Center(child: app.buildTile(size, count))),
        );
        await t.pump();
        expect(find.byType(PeopleTile), findsOneWidget);
        expect(
          find.text('People'),
          size == TileSize.small ? findsNothing : findsOneWidget,
        );
        for (var i = 0; i < 30; i++) {
          await t.pump(const Duration(milliseconds: 2000));
          await t.pump(const Duration(milliseconds: 130));
        }
        expect(t.takeException(), isNull);
      }
    }
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('People is pinned and launches from Start', (t) async {
    final registry = AppRegistry()..clear();
    addTearDown(registry.clear);
    PeopleApp.register();
    await start(t, home: const LauncherPage());
    // The Start tile owns gestures, the face only paints the grid.
    await t.tapAt(t.getCenter(find.byType(PeopleTile)));
    await t.pumpAndSettle();
    expect(find.byType(PeopleApp), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
