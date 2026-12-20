import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metro_ui/app.dart';
import 'package:metro_ui/metro_theme_extensions.dart';
import 'package:metro_ui/uix_metrics.dart';
import 'package:windows_phone_simulator/app_registry.dart';
import 'package:windows_phone_simulator/launcher.dart';
import 'package:windows_phone_simulator/start_menu.dart';
import 'package:windows_phone_simulator/start_menu_motion.dart';

App _app(String id, String name) => App(
  id: id,
  name: name,
  icon: const Icon(Icons.phone),
  page: Text('$name page'),
  supportsWide: true,
  tile: Builder(
    builder: (context) => ColoredBox(
      color: Colors.blue,
      key: ValueKey('$id-${StartTileMetrics.of(context).size.name}'),
    ),
  ),
);

TileModel _tile(App app, TileSize size, int x, int y) => TileModel(
  instanceId: app.id,
  app: app,
  currentSize: size,
  gridX: x,
  gridY: y,
);

Future<void> _designViewport(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(384, 640));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

String _imageAt(WidgetTester tester, Finder button) =>
    (tester
                .widget<Image>(
                  find.descendant(of: button, matching: find.byType(Image)),
                )
                .image
            as AssetImage)
        .assetName;

void main() {
  test('WP8 grid motion follows the tile resource tracks', () {
    const out = StartTileTransition.forwardOut;
    const back = StartTileTransition.backwardIn;
    expect(out.rotationAt(0), 0);
    expect(out.rotationAt(167), closeTo(50 * math.pi / 180, .00001));
    expect(out.opacityAt(166), 1);
    expect(out.opacityAt(167), 0);
    expect(back.rotationAt(0), closeTo(80 * math.pi / 180, .00001));
    expect(back.rotationAt(250), 0);
    expect(back.opacityAt(10), 0);
    expect(back.opacityAt(20), 1);
    expect(
      out.delayFor(
        column: 1,
        columns: 4,
        topInViewport: 30,
        viewportHeight: 640,
        cellSize: 79.2,
        cellSpacing: 9.6,
        clicked: true,
      ),
      350,
    );
    expect(
      out.delayFor(
        column: 1,
        columns: 4,
        topInViewport: 600,
        viewportHeight: 640,
        cellSize: 79.2,
        cellSpacing: 9.6,
        clicked: false,
      ),
      50,
    );
  });

  testWidgets('WP8.1 IE tile follows native Root and reaches screen top', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(384, 638.4));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final viewport = GlobalKey();
    final clock = AnimationController(
      vsync: const TestVSync(),
      duration: const Duration(milliseconds: 128),
      value: math.log(1 + .6 * 149) / math.log(150),
    );
    addTearDown(clock.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          extensions: const [
            MetroSystemThemeData(version: MetroDesignVersion.wp81),
          ],
        ),
        home: Stack(
          key: viewport,
          children: [
            Positioned(
              left: 357 * .8,
              top: 54 * .8,
              child: StartTransitionTransform(
                clock: clock,
                transition: StartTileTransition.wp81ForwardOut,
                delay: 0,
                cameraViewport: viewport,
                rotationBounds: const Rect.fromLTWH(
                  -333 * .8,
                  0,
                  432 * .8,
                  99 * .8,
                ),
                child: const SizedBox(
                  key: ValueKey('native-ie'),
                  width: 99 * .8,
                  height: 99 * .8,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final face = find.byKey(const ValueKey('native-ie'));
    // Original video frame 192: IE left edge ~287, right edge ~389.
    // The native Root gives ~30 degrees, x=(286.933,388.874), top y=(9.759,-4.355).
    expect(tester.getTopLeft(face).dx, closeTo(287 * .8, 1));
    expect(tester.getTopRight(face).dx, closeTo(389 * .8, 1));
    expect(tester.getTopLeft(face).dy, closeTo(10 * .8, 1));
    expect(tester.getTopRight(face).dy, lessThan(0));
  });

  test('WP8.1 release uses its own track and viewport camera distance', () {
    final out = StartTileTransition.forwardOut.forVersion(
      MetroDesignVersion.wp81,
    );
    expect(out.durationMs, 128);
    expect(out.rotationAt(128), closeTo(50 * math.pi / 180, .00001));
    expect(out.opacityAt(126), 1);
    expect(out.opacityAt(127), .5);
    expect(out.opacityAt(128), 0);
    expect(uixPerspective, .00078125);
    expect(uixCameraPerspective(384, 640), .00078125);
    expect(uixCameraPerspective(640, 384), .00078125);
    expect(uixCameraPerspective(384, 682.6666666666666), .000732421875);
    expect(uixCameraPerspective(384, 640, zn: 4), .000390625);
  });

  testWidgets(
    'six columns use WVGA spacing, density-aware delays and one projection',
    (tester) async {
      await _designViewport(tester);
      final grid = GlobalKey<StartMenuState>();
      final initial = [
        _tile(_app('left', 'Left'), TileSize.medium, 0, 0),
        _tile(_app('middle', 'Middle'), TileSize.medium, 2, 0),
        _tile(_app('edge', 'Edge'), TileSize.medium, 4, 0),
      ];
      Widget host(int columns) => MaterialApp(
        builder: (context, child) => Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()..setEntry(3, 2, .000795),
          child: child,
        ),
        theme: ThemeData(
          extensions: const [
            MetroSystemThemeData(version: MetroDesignVersion.wp81),
          ],
        ),
        home: StartMenu(key: grid, columns: columns, initialTiles: initial),
      );
      await tester.pumpWidget(host(6));

      final edge = find.byKey(const ValueKey('edge-medium'));
      final left = find.byKey(const ValueKey('left-medium'));
      final middle = find.byKey(const ValueKey('middle-medium'));
      final leftBounds = tester.getRect(left);
      final bounds = tester.getRect(edge);
      expect(leftBounds.left, closeTo(12 * .8, .001));
      expect(bounds.right, closeTo(468 * .8, .001));
      expect(bounds.width, closeTo((2 * 66 + 12) * .8, .001));
      expect(
        tester.getRect(middle).left - leftBounds.right,
        closeTo(12 * .8, .001),
      );
      final flight = grid.currentState!.startPushNextAnimations('edge');
      await tester.pump();
      double delayOf(Finder face) => tester
          .widget<StartTransitionTransform>(
            find.ancestor(
              of: face,
              matching: find.byType(StartTransitionTransform),
            ),
          )
          .delay;
      const nativeOrigin = 640 - (2 * 66 - 12) * .8;
      final leftYDelay = (nativeOrigin - leftBounds.top) * 25 / (66 * .8);
      expect(delayOf(left), closeTo(leftYDelay + 125, .001));
      expect(delayOf(left) - delayOf(middle), closeTo(50, .001));
      expect(delayOf(edge), 350);
      await tester.pump(const Duration(milliseconds: 472));
      final degrees = 50 * (math.pow(150, 122 / 128) - 1) / 149;
      final angle = degrees * math.pi / 180;
      final pivotX = leftBounds.left - .1 * (bounds.right - leftBounds.left);
      final dx = bounds.right - pivotX;
      final x = pivotX + dx * math.cos(angle) - 40 * math.sin(angle);
      final z = 40 * (1 - math.cos(angle)) - dx * math.sin(angle);
      final projectedX = 192 + (x - 192) / (1 + z / 1280);
      expect(tester.getTopRight(edge).dx, closeTo(projectedX, .001));
      expect(projectedX, lessThan(384));

      await tester.pump(const Duration(milliseconds: 20));
      await flight;
      await tester.pumpWidget(host(4));
      final placed = grid.currentState!.tiles;
      expect(placed.map((tile) => (tile.gridX, tile.gridY)), [
        (0, 0),
        (2, 0),
        (0, 2),
      ]);
    },
  );

  test('dense-grid dimensions affect the vertical feather and apps origin', () {
    const secondRowY = 100.0;
    final out = StartTileTransition.forwardOut.forVersion(
      MetroDesignVersion.wp81,
    );
    double tileDelay(double top) => out.delayFor(
      column: 5,
      columns: 6,
      topInViewport: top,
      viewportHeight: 640,
      cellSize: 52.8,
      cellSpacing: 9.6,
      clicked: false,
    );
    expect(
      tileDelay(secondRowY) - tileDelay(secondRowY + 62.4),
      closeTo(62.4 * 25 / 52.8, .001),
    );
    expect(
      out.delayForApp(
        topInViewport: secondRowY,
        viewportHeight: 640,
        cellSize: 52.8,
        cellSpacing: 9.6,
        clicked: false,
      ),
      closeTo((544 - secondRowY) * 20 / 49.6, .001),
    );
  });

  testWidgets('WVGA grid holds four 99-unit cells with a 12-unit gap', (
    tester,
  ) async {
    await _designViewport(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: StartMenu(
          initialTiles: [
            _tile(_app('a', 'Alpha'), TileSize.medium, 0, 0),
            _tile(_app('b', 'Beta'), TileSize.small, 2, 0),
            _tile(_app('c', 'Charlie'), TileSize.wide, 0, 2),
          ],
          onOpenApps: () {},
        ),
      ),
    );
    final medium = tester.getRect(find.byKey(const ValueKey('a-medium')));
    final small = tester.getRect(find.byKey(const ValueKey('b-small')));
    final wide = tester.getRect(find.byKey(const ValueKey('c-wide')));
    expect(medium.left, closeTo(24 * .8, .001));
    expect(medium.top, closeTo(95 * .8, .001));
    expect(medium.width, closeTo(210 * .8, .001));
    expect(small.width, closeTo(99 * .8, .001));
    expect(small.left - medium.right, closeTo(12 * .8, .001));
    expect(wide.width, closeTo(432 * .8, .001));
    expect(wide.top - medium.bottom, closeTo(12 * .8, .001));
    final footer = tester.getRect(find.bySemanticsLabel('All apps'));
    expect(footer.top - wide.bottom, closeTo(2 * .8, .001));
  });

  testWidgets('a cancelled drag restores the committed cell', (tester) async {
    await _designViewport(tester);
    final grid = GlobalKey<StartMenuState>();
    await tester.pumpWidget(
      MaterialApp(
        home: StartMenu(
          key: grid,
          initialTiles: [_tile(_app('a', 'Alpha'), TileSize.medium, 0, 0)],
        ),
      ),
    );
    final face = find.byKey(const ValueKey('a-medium'));
    await tester.longPress(face);
    await tester.pumpAndSettle();
    final drag = await tester.startGesture(tester.getCenter(face));
    await drag.moveBy(const Offset(25, 0));
    await drag.moveBy(const Offset(94, 0));
    await tester.pump(const Duration(milliseconds: 120));
    expect(grid.currentState!.tiles.single.gridX, 1);
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(grid.currentState!.tiles.single.gridX, 0);
    expect(grid.currentState!.isEditMode, isTrue);
  });

  testWidgets('a single obstruction moves sideways before it moves up', (
    tester,
  ) async {
    await _designViewport(tester);
    final grid = GlobalKey<StartMenuState>();
    await tester.pumpWidget(
      MaterialApp(
        home: StartMenu(
          key: grid,
          initialTiles: [
            _tile(_app('anchor', 'Anchor'), TileSize.small, 0, 0),
            _tile(_app('a', 'Alpha'), TileSize.small, 0, 1),
            _tile(_app('b', 'Beta'), TileSize.small, 2, 1),
          ],
        ),
      ),
    );
    final face = find.byKey(const ValueKey('a-small'));
    await tester.longPress(face);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    final drag = await tester.startGesture(tester.getCenter(face));
    await drag.moveBy(const Offset(25, 0));
    await drag.moveBy(const Offset(179, 0));
    await tester.pump(const Duration(milliseconds: 120));
    await drag.up();
    await tester.pump();
    final placed = grid.currentState!.tiles;
    final active = placed.singleWhere((tile) => tile.instanceId == 'a');
    final obstruction = placed.singleWhere((tile) => tile.instanceId == 'b');
    expect((active.gridX, active.gridY), (2, 1));
    expect((obstruction.gridX, obstruction.gridY), (3, 1));
  });

  testWidgets('a one-cell move can push a three-tile chain', (tester) async {
    await _designViewport(tester);
    final grid = GlobalKey<StartMenuState>();
    await tester.pumpWidget(
      MaterialApp(
        home: StartMenu(
          key: grid,
          initialTiles: [
            _tile(_app('drag', 'Drag'), TileSize.small, 0, 1),
            for (var column = 0; column < 3; column++)
              _tile(
                _app('block$column', 'Block $column'),
                TileSize.small,
                column,
                0,
              ),
          ],
        ),
      ),
    );
    final face = find.byKey(const ValueKey('drag-small'));
    await tester.longPress(face);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    final drag = await tester.startGesture(tester.getCenter(face));
    await drag.moveBy(const Offset(0, -25));
    await drag.moveBy(const Offset(0, -90));
    await drag.up();
    await tester.pump();

    expect(
      {
        for (final tile in grid.currentState!.tiles)
          tile.instanceId: (tile.gridX, tile.gridY),
      },
      {'drag': (0, 0), 'block0': (1, 0), 'block1': (2, 0), 'block2': (3, 0)},
    );
  });

  testWidgets('contained blockers move together into a neighboring rectangle', (
    tester,
  ) async {
    await _designViewport(tester);
    final grid = GlobalKey<StartMenuState>();
    await tester.pumpWidget(
      MaterialApp(
        home: StartMenu(
          key: grid,
          initialTiles: [
            _tile(_app('drag', 'Drag'), TileSize.medium, 2, 0),
            _tile(_app('upper', 'Upper'), TileSize.small, 0, 0),
            _tile(_app('lower', 'Lower'), TileSize.small, 1, 1),
          ],
        ),
      ),
    );
    final face = find.byKey(const ValueKey('drag-medium'));
    await tester.longPress(face);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    final drag = await tester.startGesture(tester.getCenter(face));
    await drag.moveBy(const Offset(-25, 0));
    await drag.moveBy(const Offset(-179, 0));
    await drag.up();
    await tester.pump();

    expect(
      {
        for (final tile in grid.currentState!.tiles)
          tile.instanceId: (tile.gridX, tile.gridY),
      },
      {'drag': (0, 0), 'upper': (2, 0), 'lower': (3, 1)},
    );
  });

  for (final columns in [4, 6]) {
    for (final track in [
      StartTileTransition.forwardIn,
      StartTileTransition.forwardOut,
      StartTileTransition.backwardIn,
    ]) {
      testWidgets('WP8 $columns columns $track projects actual tile Roots', (
        tester,
      ) async {
        await _designViewport(tester);
        final grid = GlobalKey<StartMenuState>();
        final tiles = [
          _tile(_app('left', 'Left'), TileSize.small, 0, 0),
          _tile(_app('middle', 'Middle'), TileSize.small, columns ~/ 2, 1),
          _tile(_app('right', 'Right'), TileSize.small, columns - 1, 0),
        ];
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              extensions: const [
                MetroSystemThemeData(version: MetroDesignVersion.wp8),
              ],
            ),
            home: StartMenu(key: grid, columns: columns, initialTiles: tiles),
          ),
        );
        final faces = [
          for (final id in ['left', 'middle', 'right'])
            find.byKey(ValueKey('$id-small')),
        ];
        final bounds = [for (final face in faces) tester.getRect(face)];
        final rootLeft = bounds.first.left;
        final finished = switch (track) {
          StartTileTransition.forwardIn =>
            grid.currentState!.startPushAnimations(),
          StartTileTransition.forwardOut =>
            grid.currentState!.startPushNextAnimations('right'),
          _ => grid.currentState!.startPopNextAnimations(),
        };
        await tester.pump();
        final motions = [
          for (final face in faces)
            tester.widget<StartTransitionTransform>(
              find.ancestor(
                of: face,
                matching: find.byType(StartTransitionTransform),
              ),
            ),
        ];
        final latest = motions.map((m) => m.delay).reduce(math.max);
        await tester.pump(
          Duration(
            microseconds: ((latest + track.durationMs * .55) * 1000).round(),
          ),
        );
        for (var i = 0; i < faces.length; i++) {
          final motion = tester.widget<StartTransitionTransform>(
            find.ancestor(
              of: faces[i],
              matching: find.byType(StartTransitionTransform),
            ),
          );
          expect(motion.transition, track);
          expect(
            motion.rotationBounds!.width,
            closeTo(bounds[i].right - rootLeft, .001),
          );
          final elapsed =
              motion.clock.value *
                  motion.clock.duration!.inMicroseconds /
                  1000 -
              motion.delay;
          final angle = track.rotationAt(elapsed);
          // WP8 GRIDCELL Root spans X+Width; STYLES sets percentX=-.3, Z=0.
          final pivot = rootLeft - .3 * (bounds[i].right - rootLeft);
          Offset expected(Offset point) {
            final dx = point.dx - pivot;
            final x = pivot + dx * math.cos(angle);
            final z = -dx * math.sin(angle);
            final w = 1 + z / 1280;
            return Offset(192 + (x - 192) / w, 320 + (point.dy - 320) / w);
          }

          final actual = [
            tester.getTopLeft(faces[i]),
            tester.getTopRight(faces[i]),
            tester.getBottomLeft(faces[i]),
            tester.getBottomRight(faces[i]),
          ];
          final native = [
            bounds[i].topLeft,
            bounds[i].topRight,
            bounds[i].bottomLeft,
            bounds[i].bottomRight,
          ];
          for (var corner = 0; corner < 4; corner++) {
            expect(
              (actual[corner] - expected(native[corner])).distance,
              lessThan(.002),
              reason:
                  'tile $i corner $corner must rotate around the native Root',
            );
          }
        }
        await tester.pumpAndSettle();
        await finished;
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final version in [MetroDesignVersion.wp8, MetroDesignVersion.wp81]) {
    for (final searching in [false, true]) {
      testWidgets(
        '$version app list Root and unclipped gutter, search=$searching',
        (tester) async {
          await _designViewport(tester);
          final registry = AppRegistry();
          registry.clear();
          addTearDown(registry.clear);
          registry.register(_app('com.ms.phone', 'Phone'));
          registry.register(
            App(
              id: 'calendar',
              name: 'Calendar',
              themeColor: Colors.red,
              icon: const SizedBox(),
              page: const Text('Calendar page'),
              tile: const SizedBox(),
            ),
          );
          final capture = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(
              key: capture,
              child: MetroApp(version: version, home: const LauncherPage()),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.bySemanticsLabel('All apps'));
          await tester.pumpAndSettle();
          if (searching) {
            await tester.tap(find.bySemanticsLabel('Search apps'));
            await tester.pumpAndSettle();
            await tester.enterText(find.byType(EditableText), 'cal');
            await tester.pumpAndSettle();
          }
          final title = find.text('Calendar');
          final row = find
              .ancestor(of: title, matching: find.byType(Row))
              .first;
          final before = tester.getRect(row);
          expect(
            tester
                .widget<ListView>(
                  find.byKey(const PageStorageKey('start-apps')),
                )
                .clipBehavior,
            Clip.hardEdge,
          );
          final face = find
              .descendant(of: row, matching: find.byType(ColoredBox))
              .first;
          await tester.tap(title);
          await tester.pump();
          expect(
            tester
                .widget<ListView>(
                  find.byKey(const PageStorageKey('start-apps')),
                )
                .clipBehavior,
            Clip.none,
          );
          final track = StartTileTransition.forwardOut.forVersion(
            version,
            appList: true,
          );
          await tester.pump(
            Duration(milliseconds: 350 + (track.durationMs * .9).round()),
          );
          final motion = tester.widget<StartTransitionTransform>(
            find.ancestor(
              of: title,
              matching: find.byType(StartTransitionTransform),
            ),
          );
          const gutter = 93 * uixScale;
          expect(motion.rotationBounds!.left, -gutter);
          expect(
            motion.rotationBounds!.width,
            closeTo(before.width + gutter, .001),
          );
          final viewport =
              motion.cameraViewport.currentContext!.findRenderObject()!
                  as RenderBox;
          final center = viewport.localToGlobal(
            viewport.size.center(Offset.zero),
          );
          final localTime =
              motion.clock.value *
                  motion.clock.duration!.inMicroseconds /
                  1000 -
              motion.delay;
          final angle = track.rotationAt(localTime);
          final pivot =
              before.left -
              gutter +
              (track.pivotX ?? 0) * (before.width + gutter);
          final dx = before.left - pivot;
          final depth = track.pivotDepth * uixScale;
          final x = pivot + dx * math.cos(angle) - depth * math.sin(angle);
          final z = depth * (1 - math.cos(angle)) - dx * math.sin(angle);
          final w =
              1 + z / (2 * math.max(viewport.size.width, viewport.size.height));
          expect(
            tester.getTopLeft(row).dx,
            closeTo(center.dx + (x - center.dx) / w, .002),
          );
          expect(
            tester.getTopLeft(row).dy,
            closeTo(center.dy + (before.top - center.dy) / w, .002),
          );
          if (!searching) {
            final box = tester.renderObject<RenderBox>(face);
            final point = box.localToGlobal(const Offset(8, 8));
            expect(point.dx, lessThan(before.left));
            final boundary =
                capture.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            await tester.runAsync(() async {
              final image = await boundary.toImage(pixelRatio: 1);
              final data = (await image.toByteData(
                format: ui.ImageByteFormat.rawRgba,
              ))!;
              final pixel =
                  (point.dy.floor() * image.width + point.dx.floor()) * 4;
              expect(data.getUint8(pixel), 244);
              expect(data.getUint8(pixel + 1), 67);
              expect(data.getUint8(pixel + 2), 54);
              image.dispose();
            });
          }
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('WP8 standalone projection fallback and app-row pivot', (
    tester,
  ) async {
    await _designViewport(tester);
    final viewport = GlobalKey();
    final clock = AnimationController(
      vsync: const TestVSync(),
      duration: const Duration(milliseconds: 167),
      value: .8,
    );
    addTearDown(clock.dispose);
    const positions = [20.0, 180.0];
    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          key: viewport,
          children: [
            for (final left in positions)
              Positioned(
                left: left,
                top: 30,
                child: StartTransitionTransform(
                  clock: clock,
                  transition: StartTileTransition.forwardOut,
                  delay: 0,
                  cameraViewport: viewport,
                  appList: left == positions.last,
                  child: SizedBox(key: ValueKey(left), width: 60, height: 30),
                ),
              ),
          ],
        ),
      ),
    );
    final radians = StartTileTransition.forwardOut.rotationAt(.8 * 167);
    for (final left in positions) {
      final pivot = left == positions.last ? left : left - .3 * 60;
      final x = pivot + (left - pivot) * math.cos(radians);
      final z = -(left - pivot) * math.sin(radians);
      expect(
        tester.getTopLeft(find.byKey(ValueKey(left))).dx,
        closeTo(192 + (x - 192) / (1 + z / 1280), .001),
      );
    }
  });

  testWidgets('WP8.1 preserves depth going into Start and back', (
    tester,
  ) async {
    await _designViewport(tester);
    final grid = GlobalKey<StartMenuState>();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          extensions: const [
            MetroSystemThemeData(version: MetroDesignVersion.wp81),
          ],
        ),
        home: StartMenu(
          key: grid,
          initialTiles: [_tile(_app('tile', 'Tile'), TileSize.medium, 2, 0)],
          onOpenApps: () {},
        ),
      ),
    );
    final face = find.byKey(const ValueKey('tile-medium'));
    final bounds = tester.getRect(face);
    final arrow = find.bySemanticsLabel('All apps');

    Future<void> checkShow(
      Future<void> Function() show,
      double initialAngle,
      double hinge,
      int hintFadeStart,
    ) async {
      final finished = show();
      await tester.pump();
      final motion = tester.widget<StartTransitionTransform>(
        find.byType(StartTransitionTransform),
      );
      expect(motion.transition.durationMs, 300);
      expect(motion.transition.opacityAt(0), 0);
      expect(motion.transition.opacityAt(5), .5);
      expect(motion.transition.opacityAt(10), 1);
      expect(
        motion.transition.rotationAt(0),
        closeTo(initialAngle * math.pi / 180, .00001),
      );
      final sampledAt = motion.delay.round() + 16;
      await tester.pump(Duration(milliseconds: sampledAt));
      final t = (sampledAt - motion.delay) / 300;
      final angle =
          initialAngle *
          (1 - (1 - math.pow(150, -t)) / (1 - 1 / 150)) *
          math.pi /
          180;
      const gridLeft = (384 - (4 * 111 - 12) * uixScale) / 2;
      final pivot = gridLeft + hinge * (bounds.right - gridLeft);

      Offset expectedAt(Offset corner) {
        final dx = corner.dx - pivot;
        final x = pivot + dx * math.cos(angle) - 80 * math.sin(angle);
        final z = 80 * (1 - math.cos(angle)) - dx * math.sin(angle);
        // Both the native intro and default cameras have Zn=2. The intro
        // camera's Eye=-1000 also scales input depth by 250 before projection.
        final divisor = 1 + z / 1280;
        return Offset(
          192 + (x - 192) / divisor,
          320 + (corner.dy - 320) / divisor,
        );
      }

      final topLeft = tester.getTopLeft(face);
      final topRight = tester.getTopRight(face);
      final bottomLeft = tester.getBottomLeft(face);
      final bottomRight = tester.getBottomRight(face);
      expect((topLeft - expectedAt(bounds.topLeft)).distance, lessThan(.001));
      expect((topRight - expectedAt(bounds.topRight)).distance, lessThan(.001));
      expect(
        (bottomLeft - expectedAt(bounds.bottomLeft)).distance,
        lessThan(.001),
      );
      expect(
        (bottomRight - expectedAt(bounds.bottomRight)).distance,
        lessThan(.001),
      );
      final leftHeight = bottomLeft.dy - topLeft.dy;
      final rightHeight = bottomRight.dy - topRight.dy;
      expect((rightHeight - leftHeight).abs(), greaterThan(10));

      final arrowOpacity = find.ancestor(
        of: arrow,
        matching: find.byType(Opacity),
      );
      await tester.pump(Duration(milliseconds: hintFadeStart + 50 - sampledAt));
      expect(
        tester.widgetList<Opacity>(arrowOpacity).map((w) => w.opacity),
        contains(closeTo(.5, .001)),
      );
      await tester.pumpAndSettle();
      await finished;
    }

    await checkShow(grid.currentState!.startPushAnimations, -80, -.1, 450);
    await checkShow(grid.currentState!.startPopNextAnimations, 50, .1, 250);
  });

  test('WP8.1 app rows use the separate return alpha track', () {
    final appRow = StartTileTransition.backwardIn.forVersion(
      MetroDesignVersion.wp81,
      appList: true,
    );
    expect(appRow.durationMs, 300);
    expect(appRow.rotationAt(0), closeTo(50 * math.pi / 180, .00001));
    expect(appRow.rotationAt(300), 0);
    expect(appRow.opacityAt(30), 0);
    expect(appRow.opacityAt(90), .5);
    expect(appRow.opacityAt(150), 1);
  });

  testWidgets('edit mode applies scale and alpha by focus and drag state', (
    tester,
  ) async {
    await _designViewport(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: StartMenu(
          initialTiles: [
            _tile(_app('a', 'Alpha'), TileSize.medium, 0, 0),
            _tile(_app('b', 'Beta'), TileSize.medium, 2, 0),
          ],
        ),
      ),
    );
    final selected = find.byKey(const ValueKey('a-medium'));
    final idle = find.byKey(const ValueKey('b-medium'));
    final original = tester.getRect(selected).width;
    await tester.longPress(selected);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(tester.getRect(selected).width, closeTo(original, .001));
    expect(tester.getRect(idle).width, closeTo(original * .9 * .925, .001));

    double alpha(Finder tile) => tester
        .widgetList<Opacity>(
          find.ancestor(of: tile, matching: find.byType(Opacity)),
        )
        .fold(1.0, (value, opacity) => value * opacity.opacity);
    expect(alpha(selected), 1);
    expect(alpha(idle), closeTo(.6, .0001));
    final selectedPosition = tester.getCenter(selected);
    final firstIdlePosition = tester.getCenter(idle);
    final drift = tester
        .widgetList<AnimatedBuilder>(
          find.ancestor(of: idle, matching: find.byType(AnimatedBuilder)),
        )
        .map((widget) => widget.animation)
        .whereType<AnimationController>()
        .singleWhere((controller) => controller.isAnimating);
    expect(drift.duration!.inMicroseconds, inInclusiveRange(5000000, 15000000));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 137));
      expect(tester.getCenter(selected), selectedPosition);
    }
    final displacement = tester.getCenter(idle) - firstIdlePosition;
    expect(displacement.dx, lessThan(0));
    expect(displacement.dy, closeTo(-displacement.dx, .001));

    final drag = await tester.startGesture(tester.getCenter(selected));
    await drag.moveBy(const Offset(25, 0));
    await drag.moveBy(const Offset(35, 0));
    await tester.pump();
    expect(alpha(selected), closeTo(.85, .0001));
    await drag.cancel();
    await tester.pump();
    expect(alpha(selected), 1);
  });

  testWidgets('dragging into the bottom edge starts scrolling after 500 ms', (
    tester,
  ) async {
    await _designViewport(tester);
    final grid = GlobalKey<StartMenuState>();
    await tester.pumpWidget(
      MaterialApp(
        home: StartMenu(
          key: grid,
          initialTiles: [
            for (var row = 0; row < 8; row++)
              _tile(_app('app$row', 'App $row'), TileSize.medium, 0, row * 2),
          ],
        ),
      ),
    );
    final face = find.byKey(const ValueKey('app0-medium'));
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    await tester.longPress(face);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final drag = await tester.startGesture(tester.getCenter(face));
    await drag.moveBy(const Offset(0, 25));
    await drag.moveTo(const Offset(96, 635));
    await tester.pump(const Duration(milliseconds: 499));
    expect(scroll.position.pixels, 0);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(scroll.position.pixels, greaterThan(70));
    await drag.cancel();
    final stopped = scroll.position.pixels;
    await tester.pump(const Duration(seconds: 1));
    expect(scroll.position.pixels, stopped);
    expect(grid.currentState!.tiles.first.gridY, 0);
  });

  testWidgets('badge updates use the native number steps and cap', (
    tester,
  ) async {
    Widget host(int count) => MaterialApp(
      home: Center(
        child: SizedBox.square(
          dimension: 168,
          child: LiveTile.iconic(icon: const Icon(Icons.phone), count: count),
        ),
      ),
    );

    await tester.pumpWidget(host(0));
    await tester.pumpWidget(host(5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 449));
    expect(find.text('1'), findsNothing);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text('1'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 750));
    expect(find.text('5'), findsOneWidget);
    await tester.pumpWidget(host(1024));
    await tester.pumpAndSettle();
    expect(find.text('999'), findsOneWidget);
    await tester.pumpWidget(host(2));
    expect(find.text('2'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('editing uses the original ${brightness.name} controls', (
      tester,
    ) async {
      await _designViewport(tester);
      final grid = GlobalKey<StartMenuState>();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: StartMenu(
            key: grid,
            initialTiles: [_tile(_app('a', 'Alpha'), TileSize.medium, 0, 0)],
          ),
        ),
      );

      await tester.longPress(find.byKey(const ValueKey('a-medium')));
      await tester.pumpAndSettle();
      expect(grid.currentState!.isEditMode, isTrue);
      final resize = find.bySemanticsLabel('Resize');
      final unpin = find.bySemanticsLabel('Unpin');
      expect(
        _imageAt(tester, resize),
        endsWith('resize_med_${brightness.name}_rest.png'),
      );
      expect(
        _imageAt(tester, unpin),
        endsWith('unpin_${brightness.name}_rest.png'),
      );
      expect(tester.getSize(resize).width, closeTo((43 + 22) * .8, .001));
      final face = tester.getRect(find.byKey(const ValueKey('a-medium')));
      final unpinRect = tester.getRect(
        find.descendant(of: unpin, matching: find.byType(Image)),
      );
      expect(unpinRect.width, closeTo(43 * .8, .001));
      expect(unpinRect.center.dx - face.right, closeTo(-.5 * .8, .001));
      expect(unpinRect.center.dy - face.top, closeTo(-12.5 * .8, .001));
      final press = await tester.startGesture(tester.getCenter(resize));
      await tester.pump();
      expect(
        _imageAt(tester, resize),
        endsWith('resize_med_${brightness.name}_down.png'),
      );
      await press.up();
      await tester.pump();
      expect(
        tester.getRect(find.byKey(const ValueKey('a-small'))).width,
        closeTo(99 * .8 * 1.5, .01),
      );
      await tester.pumpAndSettle();
      expect(grid.currentState!.tiles.single.currentSize, TileSize.small);
      expect(
        _imageAt(tester, resize),
        endsWith('resize_small_${brightness.name}_rest.png'),
      );
      await tester.tap(resize);
      await tester.pumpAndSettle();
      expect(grid.currentState!.tiles.single.currentSize, TileSize.wide);
      expect(
        _imageAt(tester, resize),
        endsWith('resize_large_${brightness.name}_rest.png'),
      );
      await tester.tap(unpin);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 299));
      expect(grid.currentState!.tiles, isNotEmpty);
      // Flutter reports AnimationStatus.completed just after the last sample.
      await tester.pump(const Duration(milliseconds: 2));
      expect(grid.currentState!.tiles, isEmpty);
    });
  }

  for (final columns in [4, 6]) {
    testWidgets('WP8.1 $columns-column edit buttons follow tile corners', (
      tester,
    ) async {
      await _designViewport(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            extensions: const [
              MetroSystemThemeData(version: MetroDesignVersion.wp81),
            ],
          ),
          home: StartMenu(
            columns: columns,
            initialTiles: [_tile(_app('a', 'Alpha'), TileSize.medium, 0, 0)],
          ),
        ),
      );

      final unpin = find.bySemanticsLabel('Unpin');
      final resize = find.bySemanticsLabel('Resize');
      Rect imageRect(Finder button) => tester.getRect(
        find.descendant(of: button, matching: find.byType(Image)),
      );

      void check(String size, double unpinY, double resizeY) {
        final tile = tester.getRect(find.byKey(ValueKey('a-$size')));
        final unpinIcon = imageRect(unpin);
        final resizeIcon = imageRect(resize);
        final iconSize = columns == 6 ? 36 : 43;
        final horizontalOffset = columns == 6 ? -5 : -1.5;
        expect(unpinIcon.width, closeTo(iconSize * .8, .001));
        expect(resizeIcon.width, closeTo(iconSize * .8, .001));
        expect(
          unpinIcon.center.dx - tile.right,
          closeTo(horizontalOffset * .8, .001),
        );
        expect(
          resizeIcon.center.dx - tile.right,
          closeTo(horizontalOffset * .8, .001),
        );
        expect(unpinIcon.center.dy - tile.top, closeTo(unpinY * .8, .001));
        expect(resizeIcon.center.dy - tile.bottom, closeTo(resizeY * .8, .001));
      }

      await tester.longPress(find.byKey(const ValueKey('a-medium')));
      await tester.pumpAndSettle();
      check('medium', columns == 6 ? -6 : -11.5, columns == 6 ? 7 : 11.5);
      await tester.tap(resize);
      await tester.pumpAndSettle();
      check('small', columns == 6 ? -10 : -11.5, columns == 6 ? 10 : 11.5);

      final hitArea = tester.getRect(resize);
      final image = imageRect(resize);
      final paddedPoint = Offset(
        (hitArea.left + image.left) / 2,
        image.center.dy,
      );
      await tester.tapAt(paddedPoint);
      await tester.pumpAndSettle();
      check('wide', columns == 6 ? -6 : -11.5, columns == 6 ? 7 : 11.5);
    });
  }

  testWidgets(
    'all apps opens a separate pane and pin brings the app to Start',
    (tester) async {
      await _designViewport(tester);
      final registry = AppRegistry();
      addTearDown(registry.clear);
      registry.register(_app('com.ms.phone', 'Phone'));
      registry.register(_app('calendar', 'Calendar'));
      await tester.pumpWidget(
        const MetroApp(version: MetroDesignVersion.wp81, home: LauncherPage()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('All apps'));
      await tester.pumpAndSettle();
      final title = find.text('Calendar');
      expect(title, findsOneWidget);
      final row = find.ancestor(of: title, matching: find.byType(Row)).first;
      expect(tester.getTopLeft(row).dx, closeTo(86 * .8, .001));
      await tester.longPress(title);
      await tester.pumpAndSettle();
      await tester.tap(find.text('pin to start'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calendar-medium')), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('All apps'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Search apps'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'cal');
      await tester.pumpAndSettle();
      expect(title, findsOneWidget);
      expect(find.text('Phone'), findsNothing);

      await tester.tap(title);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Calendar page'), findsNothing);
      await tester.pumpAndSettle();
      final app = find.text('Calendar page');
      expect(app, findsOneWidget);
      Navigator.of(tester.element(app)).pop();
      await tester.pumpAndSettle();
      expect(title, findsOneWidget);
      expect(find.byType(EditableText), findsOneWidget);
      final returnMotion = tester.widget<StartTransitionTransform>(
        find.ancestor(
          of: title,
          matching: find.byType(StartTransitionTransform),
        ),
      );
      expect(returnMotion.transition, StartTileTransition.wp81AppBackwardIn);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsNothing);
      expect(find.text('Phone'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calendar-medium')), findsOneWidget);
    },
  );
}
