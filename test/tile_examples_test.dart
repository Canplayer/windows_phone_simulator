import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metro_ui/app.dart';
import 'package:metro_ui/metro_theme_extensions.dart';
import 'package:windows_phone_simulator/app_registry.dart';
import 'package:windows_phone_simulator/apps/livetiledemo/livephotodemo.dart';
import 'package:windows_phone_simulator/launcher.dart';
import 'package:windows_phone_simulator/start_menu.dart';

void main() {
  setUp(() {
    AppRegistry().clear();
    TileExample.registerAll();
  });
  tearDown(AppRegistry().clear);
  for (final sample in TileExample.values) {
    testWidgets(
      'Pin ${sample.name}, preview all sizes, switch to six columns',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(384, 700);
        addTearDown(t.view.reset);
        final app = AppRegistry().apps.singleWhere(
          (a) => a.name == 'Tiles · ${sample.name}',
        );
        await t.pumpWidget(
          const MetroApp(
            version: MetroDesignVersion.wp81,
            home: LauncherPage(),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(find.bySemanticsLabel('All apps'));
        await t.pumpAndSettle();
        await t.longPress(find.text(app.name));
        await t.pumpAndSettle();
        await t.tap(find.text('pin to start'));
        await t.pumpAndSettle();
        expect(
          t.state<StartMenuState>(find.byType(StartMenu)).isPinned(app),
          isTrue,
        );
        expect(find.byWidget(app.tile), findsOneWidget);
        await t.pumpWidget(
          MetroApp(version: MetroDesignVersion.wp81, home: app.page),
        );
        await t.pump();
        expect(find.byWidget(app.tile), findsNWidgets(3));
        await t.pumpWidget(
          MetroApp(
            version: MetroDesignVersion.wp81,
            home: Column(
              children: [
                for (final size in TileSize.values) app.buildTile(size, 6),
              ],
            ),
          ),
        );
        await t.pump(const Duration(milliseconds: 12500));
        await t.pump(const Duration(milliseconds: 1250));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
