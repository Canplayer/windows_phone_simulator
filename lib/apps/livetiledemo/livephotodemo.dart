import 'package:flutter/widgets.dart';
import 'package:metro_ui/metro_theme_extensions.dart';
import 'package:metro_ui/page_scaffold.dart';
import 'package:metro_ui/uix_metrics.dart';
import 'package:metro_ui/widgets/list_picker.dart';
import 'package:metro_ui/widgets/page_header.dart';

import '../../app_registry.dart';
import '../../simulator_settings.dart';
import '../../start_menu.dart';

final _photos = List.generate(
  9,
  (i) => AssetImage('$startAssets/sample_photo_tile_0$i.jpg'),
  growable: false,
);

/// Each sample is an independent pinnable application. Only its data is
/// shared between the page preview and the pinned tile.
enum TileExample {
  iconic(
    'email',
    'mail',
    'Icon and count move together. Wide adds message text.',
  ),
  flip('camera', 'camera', 'A photo and corner badge flip to a text update.'),
  cycle(
    'photos',
    'photos',
    'Nine WP8 sample photos scroll in sequence. Small uses a static image.',
  ),
  mixed(
    'maps',
    'maps',
    'A simulator extension combining an Iconic front with a Flip back.',
  ),
  custom(
    'people',
    'mosaic',
    'An example of a free-form Flutter widget. The app supplies every cell.',
  );

  const TileExample(this.asset, this.label, this.description);
  final String asset, label, description;
  bool get hasCount => this == iconic || this == flip || this == mixed;
  bool get flips => this == flip || this == mixed || this == custom;

  static void registerAll() {
    for (final example in values) {
      final options = ValueNotifier((
        count: example == flip ? 3 : 12,
        style: FlipStyle.smooth,
      ));
      final face = ValueListenableBuilder(
        valueListenable: options,
        builder: (context, value, _) => example.build(value.count, value.style),
      );
      final name = 'Tiles · ${example.name}';
      late final App app;
      app = App(
        id: example == cycle
            ? 'com.canplayer.livephotodemo'
            : 'com.canplayer.tiles.${example.name}',
        name: name,
        icon: Image.asset(
          '$startAssets/app_${example.asset}.png',
          fit: BoxFit.contain,
        ),
        page: Builder(
          builder: (_) =>
              _ExamplePage(example: example, app: app, options: options),
        ),
        tile: face,
        supportsWide: true,
      );
      AppRegistry().register(app);
    }
  }

  LiveTile build(int count, FlipStyle style) => switch (this) {
    iconic => LiveTile.iconic(
      icon: Image.asset('$startAssets/email.png', fit: BoxFit.contain),
      smallIcon: Image.asset(
        '$startAssets/email_small.png',
        fit: BoxFit.contain,
      ),
      count: count,
      title: label,
      wideContent: const ['Alex', 'Weekend plans', 'See you at noon.'],
    ),
    flip => LiveTile.flip(
      title: label,
      count: count,
      flipStyle: style,
      backgroundImage: _photos[1],
      wideBackgroundImage: _photos[2],
      smallBackgroundImage: _photos[6],
      backTitle: label,
      backContent: 'New pictures in your camera roll',
    ),
    cycle => LiveTile.cycle(
      title: label,
      images: _photos,
      smallBackgroundImage: const AssetImage('$startAssets/photos_small.png'),
    ),
    mixed => LiveTile.flip(
      flipStyle: style,
      front: LiveTile.iconic(
        title: label,
        count: count,
        icon: Image.asset('$startAssets/maps.png', fit: BoxFit.contain),
        smallIcon: Image.asset(
          '$startAssets/maps_small.png',
          fit: BoxFit.contain,
        ),
      ),
      backTitle: label,
      backContent: 'New places saved to favorites',
    ),
    custom => LiveTile.custom(
      flipStyle: style,
      children: const [_PhotoGrid(0), _PhotoGrid(4)],
    ),
  };
}

class _PhotoGrid extends StatelessWidget {
  const _PhotoGrid(this.start);
  final int start;
  @override
  Widget build(BuildContext context) {
    final m = StartTileMetrics.of(context);
    final columns = m.wide ? 4 : 2;
    return Column(
      children: [
        for (var row = 0; row < 2; row++)
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var col = 0; col < columns; col++)
                  Expanded(
                    child: Image(
                      image:
                          _photos[(start + row * columns + col) %
                              _photos.length],
                      fit: BoxFit.cover,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ExamplePage extends StatelessWidget {
  const _ExamplePage({
    required this.example,
    required this.app,
    required this.options,
  });
  final TileExample example;
  final App app;
  final ValueNotifier<({int count, FlipStyle style})> options;

  @override
  Widget build(BuildContext context) {
    final columns =
        SimulatorSettingsScope.maybeOf(context)?.settings.startMenuColumns ?? 4;
    final classic =
        MetroSystemThemeData.of(context).version == MetroDesignVersion.wp7;
    const gap = SizedBox(height: 16 * uixScale);
    return MetroPageScaffold(
      header: MetroPageHeader(
        title: const Text('LIVE TILES'),
        singlePivotHeader: Text(example.name),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24 * uixScale),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  flex: 2,
                  child: app.buildTile(TileSize.medium, columns),
                ),
                if (!classic) ...[
                  const SizedBox(width: 12 * uixScale),
                  Flexible(child: app.buildTile(TileSize.small, columns)),
                ],
              ],
            ),
            const SizedBox(height: 12 * uixScale),
            Align(
              alignment: Alignment.centerLeft,
              child: app.buildTile(TileSize.wide, columns),
            ),
            gap,
            Text(example.description),
            ValueListenableBuilder(
              valueListenable: options,
              builder: (context, value, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (example.hasCount) ...[
                    gap,
                    const Text('count'),
                    ListPicker<int>(
                      title: 'count',
                      value: value.count,
                      items: const [0, 1, 2, 3, 9, 10, 12, 99, 100, 999],
                      itemLabel: (i) => '$i',
                      onChanged: (count) =>
                          options.value = (count: count, style: value.style),
                    ),
                  ],
                  if (example.flips) ...[
                    gap,
                    const Text('flip style'),
                    ListPicker<FlipStyle>(
                      title: 'flip style',
                      items: FlipStyle.values,
                      value: value.style,
                      itemLabel: (style) => style.name,
                      onChanged: (style) =>
                          options.value = (count: value.count, style: style),
                    ),
                  ],
                ],
              ),
            ),
            gap,
            Text(
              'In All apps, press and hold ${app.name}, then choose “pin to start”.',
            ),
          ],
        ),
      ),
    );
  }
}
