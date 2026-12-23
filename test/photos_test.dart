import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metro_ui/app.dart';
import 'package:metro_ui/application_bar.dart';
import 'package:metro_ui/widgets/uix_text.dart';
import 'package:windows_phone_simulator/app_registry.dart';
import 'package:windows_phone_simulator/apps/photo/photos.dart';
import 'package:windows_phone_simulator/launcher.dart';
import 'package:windows_phone_simulator/start_menu.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => UixText.preloadFontMetrics('packages/metro_ui/Segoe WP'));
  Future<void> start(WidgetTester t, {double width = 384}) async {
    await t.binding.setSurfaceSize(Size(width, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MetroApp(
        themeMode: width == 384 ? MetroThemeMode.dark : MetroThemeMode.light,
        home: PhotosApp(),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.tap(f.hitTestable().first);
    await t.pumpAndSettle();
  }

  Future<void> next(WidgetTester t) async {
    await t.dragFrom(const Offset(275, 355), const Offset(-240, 0));
    await t.pumpAndSettle();
  }

  Finder key(String k) => find.byKey(ValueKey(k));
  Finder button(String label) =>
      find.byWidgetPredicate((w) => w is MetroAppBarButton && w.label == label);
  Future<void> back(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
  }

  Future<void> pinch(WidgetTester t) async {
    final left = await t.startGesture(const Offset(40, 320), pointer: 1);
    final right = await t.startGesture(const Offset(344, 320), pointer: 2);
    await t.pump();
    for (var i = 0; i < 6; i++) {
      await left.moveBy(const Offset(14, 0));
      await right.moveBy(const Offset(-14, 0));
      await t.pump(const Duration(milliseconds: 18));
    }
    await left.up();
    await right.up();
    await t.pumpAndSettle();
  }

  testWidgets('Filmstrip coasts past one photo and stops at album end', (
    t,
  ) async {
    await start(t);
    await tap(t, find.text('Camera Roll'));
    await tap(t, key('photo-0'));
    await pinch(t);
    await t.flingFrom(const Offset(350, 320), const Offset(-250, 0), 3000);
    await t.pumpAndSettle();
    final last = find.descendant(
      of: key('spv-4'),
      matching: find.byType(Image),
    );
    expect(t.getCenter(last).dx, closeTo(192, .5));
    await back(t);
    expect(t.getCenter(last).dx, closeTo(192, .5));
  });
  testWidgets('Photos rolls through all hub panes and opens favorites', (
    t,
  ) async {
    await start(t);
    for (final name in ['favorites', "what's new", 'apps', 'Camera Roll']) {
      await next(t);
      expect(find.text(name).hitTestable(), findsWidgets);
    }
    await next(t);
    expect(t.getSize(key('wall-0').first).width, closeTo(173 * .8, .01));
    await tap(t, key('wall-0'));
    expect(key('spv'), findsOneWidget);
    await back(t);
    expect(find.text('favorites').hitTestable(), findsWidgets);
  });
  testWidgets('Gallery links, album sizes, date, favorites and people pivots', (
    t,
  ) async {
    await start(t);
    await tap(t, find.text('albums'));
    await tap(t, find.text('Saved Pictures'));
    expect(t.getSize(key('photo-5').first).width, closeTo(99 * .8, .01));
    await back(t);
    await next(t);
    expect(find.text('december 2012').hitTestable(), findsWidgets);
    await next(t);
    expect(key('photo-8').hitTestable(), findsWidgets);
    await next(t);
    await tap(t, find.text('Alice Chen'));
    expect(key('photo-3'), findsWidgets);
  });
  testWidgets('Camera roll supports select, cancellation and local deletion', (
    t,
  ) async {
    await start(t, width: 320);
    await tap(t, find.text('Camera Roll'));
    await tap(t, button('select'));
    await tap(t, key('photo-0'));
    expect(find.text('1 selected'), findsWidgets);
    await back(t);
    await tap(t, button('select'));
    await tap(t, key('photo-0'));
    await tap(t, button('delete'));
    await tap(t, find.text('delete'));
    expect(key('photo-0'), findsNothing);
    expect(key('photo-1'), findsWidgets);
  });
  testWidgets('Single-photo viewer swipes and double-taps back to fit', (
    t,
  ) async {
    await start(t);
    await tap(t, find.text('Camera Roll'));
    await tap(t, key('photo-0'));
    await next(t);
    expect(
      t
          .getCenter(
            find.descendant(of: key('spv-1'), matching: find.byType(Image)),
          )
          .dx,
      closeTo(192, .5),
    );
    await t.tapAt(const Offset(190, 350));
    await t.pump(const Duration(milliseconds: 80));
    await t.tapAt(const Offset(190, 350));
    await t.pumpAndSettle();
    expect(key('spv-0'), findsNothing);
    await back(t);
    expect(key('spv-0'), findsWidgets);
    await back(t);
    expect(key('spv'), findsNothing);
  });
  testWidgets(
    'Pinch enters filmstrip, tap restores single photo and hold opens menu',
    (t) async {
      await start(t);
      await tap(t, find.text('Camera Roll'));
      await tap(t, key('photo-0'));
      await pinch(t);
      final strip = t
          .getCenter(
            find.descendant(of: key('spv-1'), matching: find.byType(Image)),
          )
          .dx;
      expect(strip, lessThan(542));
      await t.tapAt(const Offset(180, 320));
      await t.pump(const Duration(milliseconds: 350));
      await t.pumpAndSettle();
      expect(
        t
            .getCenter(
              find.descendant(of: key('spv-1'), matching: find.byType(Image)),
            )
            .dx,
        greaterThan(strip),
      );
      await t.longPress(key('spv'));
      await t.pumpAndSettle();
      expect(find.text('remove from favorites').hitTestable(), findsWidgets);
      await tap(t, find.text('remove from favorites'));
      await back(t);
      await back(t);
      await next(t);
      expect(key('wall-0'), findsNothing);
    },
  );
  testWidgets('Manual background picker returns to Photos', (t) async {
    await start(t);
    MetroAppBarScope.controllerOf(t.element(find.byType(PhotosApp)))!
        .openMenu();
    await t.pumpAndSettle();
    await tap(t, find.text('choose background'));
    await tap(t, find.text('Saved Pictures'));
    await tap(t, key('photo-5'));
    expect(find.byKey(const ValueKey(5)), findsWidgets);
    expect(find.text('Camera Roll').hitTestable(), findsWidgets);
  });
  testWidgets('Date header opens month selector and returns to gallery', (
    t,
  ) async {
    await start(t);
    await tap(t, find.text('date'));
    await tap(t, find.text('december 2012'));
    await t.tap(find.text('october 2012').hitTestable().last);
    await t.pumpAndSettle();
    expect(key('photo-6').hitTestable(), findsWidgets);
  });
  testWidgets(
    'Photos manifest supplies the small glyph and ordered cycle for both densities',
    (t) async {
      final registry = AppRegistry()..clear();
      addTearDown(registry.clear);
      PhotosApp.register();
      final app = registry.apps.single;
      for (final columns in [4, 6]) {
        for (final size in TileSize.values) {
          await t.pumpWidget(
            MetroApp(
              key: ValueKey((size, columns)),
              home: Center(child: app.buildTile(size, columns)),
            ),
          );
          await t.pump();
          if (size == TileSize.small) {
            expect(
              find.image(const AssetImage('$startAssets/photos_small.png')),
              findsOneWidget,
            );
          } else {
            expect(
              find.image(
                const AssetImage('$startAssets/sample_photo_tile_00.jpg'),
              ),
              findsOneWidget,
            );
            await t.pump(const Duration(milliseconds: 2500));
            await t.pump();
            await t.pump(const Duration(milliseconds: 12500));
            await t.pump(const Duration(milliseconds: 1));
            expect(
              find.image(
                const AssetImage('$startAssets/sample_photo_tile_02.jpg'),
              ),
              findsOneWidget,
            );
          }
        }
      }
      await t.pumpWidget(const MetroApp(home: LauncherPage()));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.byWidget(app.tile).first);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(PhotosApp), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
}
