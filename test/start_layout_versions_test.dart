import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metro_ui/app.dart';
import 'package:metro_ui/animations.dart';
import 'package:metro_ui/widgets/panorama.dart';

import 'dart:math' as math;

import 'package:metro_ui/metro_theme_extensions.dart';
import 'package:windows_phone_simulator/app_registry.dart';
import 'package:windows_phone_simulator/launcher.dart';
import 'package:windows_phone_simulator/start_menu.dart';

App app(String id) => App(
  id: id,
  name: id,
  icon: const SizedBox(),
  page: Text('$id page'),
  supportsWide: true,
  tile: Builder(
    builder: (context) => ColoredBox(
      color: Colors.blue,
      key: ValueKey('$id-${StartTileMetrics.of(context).size.name}'),
    ),
  ),
);
TileModel tile(String id, int x, int y, {TileSize size = TileSize.medium}) =>
    TileModel(
      instanceId: id,
      app: app(id),
      currentSize: size,
      gridX: x,
      gridY: y,
    );
Future<void> viewport(WidgetTester t) async {
  await t.binding.setSurfaceSize(const Size(384, 640));
  addTearDown(() => t.binding.setSurfaceSize(null));
}

void main() {
  for (final (version, left, top, width) in [
    (MetroDesignVersion.wp7, 28.0, 93.0, 173.0),
    (MetroDesignVersion.wp8, 24.0, 95.0, 210.0),
    (MetroDesignVersion.wp81, 24.0, 56.0, 210.0),
  ]) {
    testWidgets('$version native first-row and tile spacing', (t) async {
      await viewport(t);
      await t.pumpWidget(
        MetroApp(
          version: version,
          home: StartMenu(
            initialTiles: [tile('a', 0, 0), tile('b', 2, 0), tile('c', 0, 2)],
          ),
        ),
      );
      await t.pumpAndSettle();
      final a = t.getRect(find.byKey(const ValueKey('a-medium')));
      final b = t.getRect(find.byKey(const ValueKey('b-medium')));
      final c = t.getRect(find.byKey(const ValueKey('c-medium')));
      expect(a.left, closeTo(left * .8, .001));
      expect(a.top, closeTo(top * .8, .001));
      expect(a.width, closeTo(width * .8, .001));
      expect(b.left - a.right, closeTo(12 * .8, .001));
      expect(c.top - a.bottom, closeTo(12 * .8, .001));
    });
  }

  for (final (version, x, y, size) in [
    (MetroDesignVersion.wp7, 26, 167, 43),
    (MetroDesignVersion.wp8, 14, 72, 45),
    (MetroDesignVersion.wp81, 25, 56, 43),
  ]) {
    testWidgets('$version horizontal stops, search glyph and software Back', (
      t,
    ) async {
      await viewport(t);
      final registry = AppRegistry()..clear();
      addTearDown(registry.clear);
      registry.register(app('com.ms.phone'));
      registry.register(app('Calendar'));
      await t.pumpWidget(
        MetroApp(version: version, home: const LauncherPage()),
      );
      await t.pumpAndSettle();
      final start = find.byType(StartMenu);
      final back = find.bySemanticsLabel('Back');
      final search = find.bySemanticsLabel('Search apps');
      expect(back, findsNothing);
      final drag = await t.startGesture(const Offset(82, 370));
      await drag.moveBy(const Offset(40, 0));
      await drag.moveBy(const Offset(175, 0));
      await t.pump();
      expect(t.getTopLeft(start).dx, closeTo(0, .01));
      await drag.moveBy(const Offset(-42, 0));
      await t.pump();
      expect(t.getTopLeft(start).dx, lessThan(-30));
      await drag.up();
      await t.pumpAndSettle();
      if (t.getTopLeft(start).dx.abs() < 1) {
        await t.tap(find.bySemanticsLabel('All apps'));
        await t.pumpAndSettle();
      }
      final icon = find
          .descendant(of: search, matching: find.byType(Image))
          .first;
      final rect = t.getRect(icon);
      expect(rect.left, closeTo(x * .8, .01));
      expect(rect.top, closeTo(y * .8, .01));
      expect(rect.width, closeTo(size * .8, .01));
      final outward = await t.startGesture(const Offset(298, 370));
      await outward.moveBy(const Offset(-40, 0));
      await outward.moveBy(const Offset(-165, 0));
      await t.pump();
      expect(t.getTopLeft(icon).dx, closeTo(rect.left, .01));
      await outward.up();
      await t.pumpAndSettle();
      await t.tapAt(rect.center);
      await t.pumpAndSettle();
      expect(back, findsOneWidget);
      expect(
        t.getRect(back).right,
        lessThan(t.getTopLeft(find.byType(EditableText)).dx),
      );
      await t.enterText(find.byType(EditableText), 'Cal');
      await t.pumpAndSettle();
      await t.tap(back);
      await t.pumpAndSettle();
      expect(find.byType(EditableText), findsNothing);
      expect(back, findsNothing);
      expect(find.text('com.ms.phone'), findsOneWidget);
      expect(t.getTopLeft(icon).dx, closeTo(rect.left, .01));
      await t.tapAt(rect.center);
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(EditableText), findsNothing);
      expect(t.getTopLeft(icon).dx, closeTo(rect.left, .01));
    });
  }

  for (final (version, top) in [
    (MetroDesignVersion.wp7, 116.0),
    (MetroDesignVersion.wp8, 95.0),
    (MetroDesignVersion.wp81, 97.0),
  ]) {
    testWidgets(
      '$version search list uses native external and internal margins',
      (t) async {
        await viewport(t);
        final registry = AppRegistry()..clear();
        addTearDown(registry.clear);
        registry.register(app('com.ms.phone'));
        registry.register(app('Calendar'));
        await t.pumpWidget(
          MetroApp(version: version, home: const LauncherPage()),
        );
        await t.pumpAndSettle();
        await t.tap(find.bySemanticsLabel('All apps'));
        await t.pumpAndSettle();
        await t.tap(find.bySemanticsLabel('Search apps'));
        await t.pumpAndSettle();
        await t.enterText(find.byType(EditableText), 'Cal');
        await t.pumpAndSettle();
        final row = find
            .ancestor(of: find.text('Calendar'), matching: find.byType(Row))
            .first;
        expect(t.getTopLeft(row).dx, closeTo(24 * .8, .001));
        expect(t.getTopLeft(row).dy, closeTo(top * .8, .001));
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'WP7 holds a full-sized popup over a zoomed wrapping list, without Resize',
    (t) async {
      await viewport(t);
      final key = GlobalKey<StartMenuState>();
      await t.pumpWidget(
        MetroApp(
          version: MetroDesignVersion.wp7,
          home: StartMenu(
            key: key,
            initialTiles: [tile('a', 0, 0), tile('b', 2, 0), tile('c', 0, 2)],
          ),
        ),
      );
      final initial = t.getRect(find.byKey(const ValueKey('a-medium')));
      final hold = await t.startGesture(initial.center);
      await t.pump(const Duration(milliseconds: 600));
      await hold.up();
      await t.pump(const Duration(milliseconds: 550));
      expect(key.currentState!.isEditMode, isTrue);
      expect(find.bySemanticsLabel('Resize'), findsNothing);
      expect(find.bySemanticsLabel('Unpin'), findsOneWidget);
      final focused = find.byKey(const ValueKey('a-medium'));
      expect(focused, findsOneWidget);
      expect(t.getSize(focused).width, closeTo(173 * .8, .001));
      final placeholder = t.renderObject<RenderBox>(
        find.byKey(const ValueKey('wp7-placeholder-a')),
      );
      final width =
          (placeholder.localToGlobal(Offset(placeholder.size.width, 0)) -
                  placeholder.localToGlobal(Offset.zero))
              .distance;
      expect(width, closeTo(173 * .8 * .8 * .95, .001));
      final background = find.byKey(const ValueKey('b-medium'));
      final opacities = t.widgetList<Opacity>(
        find.ancestor(of: background, matching: find.byType(Opacity)),
      );
      expect(opacities.any((o) => (o.opacity - .7).abs() < .001), isTrue);
      await t.tap(find.bySemanticsLabel('Unpin'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 301));
      await t.pump();
      expect(find.byKey(const ValueKey('a-medium')), findsNothing);
      expect(key.currentState!.tiles.map((t) => t.instanceId), ['b', 'c']);
      key.currentState!.exitEditMode();
      await t.pump(const Duration(milliseconds: 250));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'WP7 popup reparents an app-owned GlobalKey without resetting its content',
    (t) async {
      await viewport(t);
      final content = GlobalKey();
      final key = GlobalKey<StartMenuState>();
      final item = App(
        id: 'keyed',
        name: 'keyed',
        icon: const SizedBox(),
        page: const SizedBox(),
        tile: SizedBox.expand(key: content),
      );
      await t.pumpWidget(
        MetroApp(
          version: MetroDesignVersion.wp7,
          home: StartMenu(
            key: key,
            initialTiles: [
              TileModel(
                instanceId: 'keyed',
                app: item,
                currentSize: TileSize.medium,
                gridX: 0,
                gridY: 0,
              ),
            ],
          ),
        ),
      );
      final originalElement = content.currentContext;
      final hold = await t.startGesture(t.getCenter(find.byKey(content)));
      await t.pump(const Duration(milliseconds: 600));
      await hold.up();
      await t.pump(const Duration(milliseconds: 550));
      expect(content.currentContext, same(originalElement));
      expect(t.getSize(find.byKey(content)).width, closeTo(173 * .8, .001));
      key.currentState!.exitEditMode();
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      final box = t.renderObject<RenderBox>(find.byKey(content));
      final width =
          (box.localToGlobal(Offset(box.size.width, 0)) -
                  box.localToGlobal(Offset.zero))
              .distance;
      expect(width, closeTo(173 * .8, .001));
      final popup = find.byKey(const ValueKey('wp7-popup-keyed'));
      await t.pump(const Duration(milliseconds: 100));
      expect(popup, findsOneWidget);
      await t.pump(const Duration(milliseconds: 1));
      expect(popup, findsNothing);
      expect(content.currentContext, same(originalElement));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('switching to WP7 does not destroy the WP8 small-tile layout', (
    t,
  ) async {
    await viewport(t);
    final version = ValueNotifier(MetroDesignVersion.wp81);
    addTearDown(version.dispose);
    final key = GlobalKey<StartMenuState>();
    await t.pumpWidget(
      ValueListenableBuilder(
        valueListenable: version,
        builder: (_, value, __) => MetroApp(
          version: value,
          home: StartMenu(
            key: key,
            initialTiles: [
              tile('a', 0, 0, size: TileSize.small),
              tile('b', 1, 0),
            ],
          ),
        ),
      ),
    );
    version.value = MetroDesignVersion.wp7;
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('a-medium')), findsOneWidget);
    version.value = MetroDesignVersion.wp81;
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('a-small')), findsOneWidget);
    expect(key.currentState!.tiles.first.currentSize, TileSize.small);
  });

  testWidgets(
    'WP7 drop into a vacant right slot preserves the original right neighbor',
    (t) async {
      await viewport(t);
      final key = GlobalKey<StartMenuState>();
      await t.pumpWidget(
        MetroApp(
          version: MetroDesignVersion.wp7,
          home: StartMenu(
            key: key,
            initialTiles: [tile('a', 0, 0), tile('b', 2, 0), tile('c', 0, 2)],
          ),
        ),
      );
      final hold = await t.startGesture(
        t.getCenter(find.byKey(const ValueKey('a-medium'))),
      );
      await t.pump(const Duration(milliseconds: 600));
      await hold.moveTo(const Offset(290, 350));
      await t.pump(const Duration(milliseconds: 220));
      await t.pump(const Duration(milliseconds: 350));
      await hold.up();
      await t.pump(const Duration(milliseconds: 250));
      expect(
        t.getTopLeft(find.byKey(const ValueKey('b-medium'))).dx,
        greaterThan(t.getTopLeft(find.byKey(const ValueKey('c-medium'))).dx),
      );
      expect(find.bySemanticsLabel('Resize'), findsNothing);
      key.currentState!.exitEditMode();
      await t.pump(const Duration(milliseconds: 250));
      expect(t.takeException(), isNull);
    },
  );

  Future<TestGesture> startDrag(
    WidgetTester t, {
    bool wide = false,
    bool wideSource = false,
  }) async {
    await viewport(t);
    await t.pumpWidget(
      MetroApp(
        version: MetroDesignVersion.wp7,
        home: StartMenu(
          initialTiles: [
            tile('a', 0, 0, size: wideSource ? TileSize.wide : TileSize.medium),
            if (!wideSource) tile('b', 2, 0),
            tile('c', 0, 2, size: wide ? TileSize.wide : TileSize.medium),
            if (!wide) tile('d', 2, 2),
          ],
        ),
      ),
    );
    final gesture = await t.startGesture(
      t.getCenter(find.byKey(ValueKey(wideSource ? 'a-wide' : 'a-medium'))),
    );
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 450));
    return gesture;
  }

  Offset slot(WidgetTester t, String id) {
    final w = t.widget<AnimatedPositioned>(
      find.byKey(ValueKey('wp7-slot-$id')),
    );
    return Offset(
      ((w.left! / .8 - 28) / 185).roundToDouble(),
      ((w.top! / .8 - 93) / 185).roundToDouble(),
    );
  }

  Matrix4 tilt(WidgetTester t, String id) =>
      t.widget<Transform>(find.byKey(ValueKey('wp7-hint-$id'))).transform;
  testWidgets(
    'WP7 hover reverses tilt without committing and cancel restores the source',
    (t) async {
      final g = await startDrag(t);
      await g.moveTo(const Offset(99, 260));
      await t.pump();
      await t.pump(const Duration(milliseconds: 410));
      expect(
        tilt(t, 'c').entry(2, 1),
        closeTo(-math.sin(40 * math.pi / 180), .001),
      );
      expect(slot(t, 'c'), const Offset(0, 1));
      await g.moveTo(const Offset(99, 348));
      await t.pump();
      await t.pump(const Duration(milliseconds: 410));
      expect(
        tilt(t, 'd').entry(2, 1),
        closeTo(math.sin(40 * math.pi / 180), .001),
      );
      await g.cancel();
      await t.pump();
      await t.pump(const Duration(milliseconds: 410));
      expect(tilt(t, 'c').isIdentity(), isTrue);
      expect(slot(t, 'a'), Offset.zero);
      expect(slot(t, 'c'), const Offset(0, 1));
      expect(find.bySemanticsLabel('Unpin'), findsOneWidget);
    },
  );

  for (final (x, order) in [
    (80.0, 'acd'),
    (150.0, 'adc'),
    (204.0, 'cad'),
    (268.0, 'dac'),
  ]) {
    testWidgets('WP7 horizontal drop at $x produces $order and preserves b', (
      t,
    ) async {
      final g = await startDrag(t);
      await g.moveTo(Offset(x, 300));
      await t.pump();
      await t.pump(const Duration(milliseconds: 410));
      expect(slot(t, 'a'), Offset.zero);
      if (x == 80) {
        expect(
          tilt(t, 'c').entry(2, 0),
          closeTo(-math.sin(40 * math.pi / 180), .001),
        );
        expect(
          tilt(t, 'd').entry(2, 1),
          closeTo(-math.sin(40 * math.pi / 180), .001),
        );
      }
      await g.up();
      await t.pump();
      await t.pump(const Duration(milliseconds: 240));
      expect(slot(t, 'b'), const Offset(1, 0));
      expect(slot(t, order[0]), const Offset(0, 1));
      expect(slot(t, order[1]), const Offset(1, 1));
      expect(slot(t, order[2]), const Offset(0, 2));
      final popup = t.getCenter(find.byKey(const ValueKey('a-medium')));
      expect(popup.dx, closeTo(order[0] == 'a' ? 111.68 : 230.08, .05));
      expect(popup.dy, closeTo(297.28, .05));
    });
  }

  testWidgets(
    'WP7 dragging a wide source below a pair leaves that pair intact',
    (t) async {
      final g = await startDrag(t, wideSource: true);
      await g.moveTo(const Offset(185, 334));
      await t.pump();
      await g.up();
      await t.pump();
      expect(slot(t, 'a'), const Offset(0, 1));
      expect(slot(t, 'c'), Offset.zero);
      expect(slot(t, 'd'), const Offset(1, 0));
    },
  );

  for (final (p, expected) in [
    (const Offset(110, 277), const Offset(0, 1)),
    (const Offset(230, 277), const Offset(1, 1)),
    (const Offset(110, 330), const Offset(0, 2)),
    (const Offset(230, 330), const Offset(1, 2)),
  ]) {
    testWidgets('WP7 wide target quadrant $p inserts in $expected', (t) async {
      final g = await startDrag(t, wide: true);
      await g.moveTo(p);
      await t.pump();
      await g.up();
      await t.pump();
      expect(slot(t, 'a'), expected);
      expect(slot(t, 'c'), Offset(0, expected.dy == 1 ? 2 : 1));
    });
  }

  testWidgets('WP7 second hold uses DragHoldDelay and swaps within a row', (
    t,
  ) async {
    final g = await startDrag(t);
    await g.up();
    await t.pump();
    final second = await t.startGesture(
      t.getCenter(find.byKey(const ValueKey('d-medium'))),
    );
    await t.pump(const Duration(milliseconds: 210));
    expect(find.byKey(const ValueKey('wp7-placeholder-d')), findsOneWidget);
    await second.moveTo(const Offset(100, 299));
    await t.pump();
    await second.up();
    await t.pump();
    expect(slot(t, 'd'), const Offset(0, 1));
    expect(slot(t, 'c'), const Offset(1, 1));
  });

  testWidgets('WP7 hover scroll repeats while stationary and stops on cancel', (
    t,
  ) async {
    await viewport(t);
    await t.pumpWidget(
      MetroApp(
        version: MetroDesignVersion.wp7,
        home: StartMenu(
          initialTiles: [
            for (var i = 0; i < 22; i++) tile('item$i', i % 2 * 2, i ~/ 2 * 2),
          ],
        ),
      ),
    );
    final g = await t.startGesture(
      t.getCenter(find.byKey(const ValueKey('item0-medium'))),
    );
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 450));
    final scroller = t
        .widget<SingleChildScrollView>(
          find.descendant(
            of: find.byType(StartMenu),
            matching: find.byType(SingleChildScrollView),
          ),
        )
        .controller!;
    await g.moveTo(const Offset(191, 590));
    await t.pump(const Duration(milliseconds: 499));
    expect(scroller.offset, 0);
    await t.pump(const Duration(milliseconds: 1));
    await t.pump(const Duration(milliseconds: 300));
    expect(scroller.offset, closeTo(358 * .8, .01));
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 300));
    expect(scroller.offset, closeTo(716 * .8, .01));
    await g.cancel();
    await t.pump();
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(seconds: 1));
    expect(scroller.offset, closeTo((93 - 12) * .8, .01));
    expect(
      t.getTopLeft(find.byKey(const ValueKey('item0-medium'))).dy,
      greaterThan(0),
    );
    expect(slot(t, 'item0'), Offset.zero);
  });

  testWidgets('WP7 arrow is fixed, rotates and moves to the app-list gutter', (
    t,
  ) async {
    await viewport(t);
    final registry = AppRegistry()..clear();
    addTearDown(registry.clear);
    registry.register(app('com.ms.phone'));
    registry.register(app('Calendar'));
    await t.pumpWidget(
      const MetroApp(version: MetroDesignVersion.wp7, home: LauncherPage()),
    );
    await t.pumpAndSettle();
    Finder arrowImage() =>
        find.image(const AssetImage('images/wp7_start/arrow.png'));
    final scrollWidget = t
        .widgetList<SingleChildScrollView>(find.byType(SingleChildScrollView))
        .firstWhere((w) => w.scrollDirection == Axis.horizontal);
    final physics = scrollWidget.physics! as PanoramaScrollPhysics;
    expect(physics.resolveTarget!(210 * .8, 0), 0);
    expect(physics.resolveTarget!(250 * .8, 0), closeTo(387 * .8, .001));
    expect(physics.resolveTarget!(5, 250), closeTo(387 * .8, .001));
    expect(physics.resolveTarget!(300, -250), 0);
    final initial = t.getRect(arrowImage());
    expect(initial.left, closeTo(413 * .8, .001));
    expect(initial.top, closeTo(93 * .8, .001));
    await t.tap(find.bySemanticsLabel('All apps'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    final horizontal = t
        .widgetList<SingleChildScrollView>(find.byType(SingleChildScrollView))
        .firstWhere((w) => w.scrollDirection == Axis.horizontal)
        .controller!;
    expect(
      t.getCenter(arrowImage()).dx + horizontal.offset,
      closeTo((413 + 21.5) * .8, .001),
    );
    final matrix = t
        .widget<Transform>(
          find
              .ancestor(of: arrowImage(), matching: find.byType(Transform))
              .first,
        )
        .transform;
    final angle = math.pi * (1 - const UixLog(10).transform(.5));
    expect(matrix.entry(0, 0), closeTo(math.cos(angle), .001));
    expect(matrix.entry(1, 0), closeTo(math.sin(angle), .001));
    await t.pumpAndSettle();
    final after = t.getRect(arrowImage());
    expect(after.left, closeTo(26 * .8, .001));
    expect(after.top, closeTo(initial.top, .001));
    final row = find
        .ancestor(of: find.text('Calendar'), matching: find.byType(Row))
        .first;
    expect(t.getTopLeft(row).dx, closeTo(98 * .8, .001));
    expect(t.getTopLeft(row).dy, closeTo(93 * .8, .001));
    expect(find.bySemanticsLabel('Back to Start'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Back to Start'));
    await t.pumpAndSettle();
    expect(t.getRect(arrowImage()).left, closeTo(initial.left, .001));
    expect(t.takeException(), isNull);
  });
}
