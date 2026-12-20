import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metro_ui/metro_theme_extensions.dart';
import 'package:metro_ui/uix_metrics.dart';
import 'package:metro_ui/widgets/uix_text.dart';
import 'package:windows_phone_simulator/start_menu.dart';

Widget host(
  Widget tile, {
  TileSize size = TileSize.medium,
  int columns = 4,
  MetroDesignVersion version = MetroDesignVersion.wp8,
}) {
  final app = App(
    id: 'test',
    name: 'test',
    icon: const SizedBox(),
    page: const SizedBox(),
    tile: tile,
    supportsWide: true,
  );
  return MaterialApp(
    theme: ThemeData(extensions: [MetroSystemThemeData(version: version)]),
    home: Center(child: app.buildTile(size, columns)),
  );
}

void main() {
  const icon = ValueKey('icon');
  const small = ValueKey('small');
  const template = LiveTile.iconic(
    title: 'Phone',
    smallTitle: 'Call',
    count: 5,
    icon: SizedBox.expand(key: icon),
    smallIcon: SizedBox.expand(key: small),
  );
  for (final columns in [4, 6]) {
    final dense = columns == 6;
    testWidgets(
      'WVGA $columns columns use separate title, icon and number metrics',
      (t) async {
        await t.pumpWidget(host(template, columns: columns));
        final tile = t.getRect(find.bySubtype<LiveTile>());
        expect(tile.width, closeTo((dense ? 144 : 210) * uixScale, .001));
        expect(
          t.getSize(find.byKey(icon)).width,
          closeTo((dense ? 84 : 126) * uixScale, .001),
        );
        final labels = t
            .widgetList<UixText>(find.byType(UixText))
            .map((w) => w.style!.fontSize);
        expect(
          labels,
          containsAll([
            uixFontSize(dense ? 12.4 : 15),
            uixFontSize(dense ? 33.6 : 48),
          ]),
        );
        await t.pumpWidget(
          host(template, columns: columns, size: TileSize.small),
        );
        expect(find.text('Phone'), findsNothing);
        expect(find.text('Call'), findsOneWidget);
        expect(
          t.getSize(find.byKey(small)).width,
          closeTo((dense ? 45 : 65) * uixScale, .001),
        );
        await t.pumpWidget(
          host(
            const LiveTile.iconic(
              title: 'Mail',
              wideContent: ['From', 'Subject', 'Body'],
              count: 9,
              icon: SizedBox(key: icon),
              smallIcon: SizedBox.square(key: small, dimension: 25),
            ),
            size: TileSize.wide,
            columns: columns,
          ),
        );
        expect(find.byKey(icon), findsNothing);
        expect(find.text('Body'), findsOneWidget);
        expect(
          t.getCenter(find.byKey(small)).dx,
          greaterThan(t.getCenter(find.bySubtype<LiveTile>()).dx),
        );
      },
    );
    testWidgets('Flip badge and small front only in $columns columns', (
      t,
    ) async {
      const flip = LiveTile.flip(
        title: 'News',
        backContent: 'Story',
        count: 110,
      );
      await t.pumpWidget(host(flip, columns: columns));
      expect(find.text('99'), findsOneWidget);
      expect(
        t.getSize(find.byType(Image)).width,
        closeTo((dense ? 25 : 37) * uixScale, .001),
      );
      await t.pumpWidget(host(flip, columns: columns, size: TileSize.small));
      await t.pump(const Duration(seconds: 15));
      expect(find.text('News'), findsNothing);
      expect(find.byType(ReaderboardText, skipOffstage: false), findsNothing);
    });
  }
  testWidgets(
    'Iconic count moves the group, WP8.1 digit changes relayout immediately',
    (t) async {
      Widget counted(int count) => host(
        LiveTile.iconic(
          icon: const SizedBox.square(key: icon, dimension: 24),
          count: count,
        ),
        version: MetroDesignVersion.wp81,
      );
      await t.pumpWidget(counted(0));
      final origin = t.getCenter(find.byKey(icon));
      await t.pumpWidget(counted(9));
      expect(find.text('9'), findsOneWidget);
      expect(t.getCenter(find.byKey(icon)).dx, lessThan(origin.dx));
      await t.pumpWidget(counted(10));
      expect(find.text('10'), findsOneWidget);
      await t.pumpWidget(counted(100));
      expect(find.text('99⁺'), findsOneWidget);
    },
  );
  testWidgets('Custom content retains state across density and size changes', (
    t,
  ) async {
    final key = GlobalKey();
    final tile = LiveTile.custom(children: [SizedBox.expand(key: key)]);
    await t.pumpWidget(host(tile));
    final element = key.currentContext;
    await t.pumpWidget(host(tile, columns: 6, size: TileSize.small));
    expect(key.currentContext, same(element));
    expect(t.getSize(find.byKey(key)).width, closeTo(66 * uixScale, .001));
  });
  testWidgets('Cycle uses the native 7s pan, 5s hold and 500ms swap', (
    t,
  ) async {
    const a = AssetImage('$startAssets/photos.png');
    const b = AssetImage('$startAssets/photos_small.png');
    const tile = LiveTile.cycle(images: [a, b], smallBackgroundImage: b);
    await t.pumpWidget(host(tile));
    double top(ImageProvider image) =>
        t.getTopLeft(find.image(image)).dy -
        t.getTopLeft(find.bySubtype<LiveTile>()).dy;
    expect(top(a), closeTo(-15 * uixScale, .001));
    await t.pump(const Duration(milliseconds: 2500));
    await t.pump();
    await t.pump(const Duration(seconds: 7));
    expect(top(a), closeTo(-90 * uixScale, .001));
    await t.pump(const Duration(seconds: 5));
    expect(top(a), closeTo(-90 * uixScale, .001));
    await t.pump(const Duration(milliseconds: 500));
    expect(top(b), closeTo(-15 * uixScale, .001));
    await t.pumpWidget(host(tile, size: TileSize.small));
    expect(find.image(a), findsNothing);
    expect(find.image(b), findsOneWidget);
  });
}
