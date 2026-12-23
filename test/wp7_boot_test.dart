import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metro_ui/app.dart';
import 'package:metro_ui/widgets/progress_bar.dart';
import 'package:windows_phone_simulator/launcher.dart';
import 'package:windows_phone_simulator/splashscreen_page.dart';

void main() {
  testWidgets('WP7 ShellFrame intro, progress, exit and Start handoff', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(384, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(const MetroApp(home: Splashscreen(startMenuColumns: 6)));
    final logo = find.byType(SvgPicture);
    final flumetro = find.text('Flumetro');
    final phone = find.text('Phone');
    double alpha(Finder f) => t
        .widget<Opacity>(
          find.ancestor(of: f, matching: find.byType(Opacity)).first,
        )
        .opacity;
    final progress = find.byType(ProgressBar);
    await t.pump(const Duration(milliseconds: 350));
    expect(alpha(logo), 1);
    expect(alpha(flumetro), 1);
    expect(alpha(phone), 0);
    expect(alpha(progress), 0);
    await t.pump(const Duration(milliseconds: 100));
    expect(alpha(phone), closeTo(.25, .001));
    await t.pump(const Duration(milliseconds: 1049));
    expect(alpha(progress), 0);
    await t.pump(const Duration(milliseconds: 1));
    expect(alpha(progress), 1);
    expect(t.getSize(logo).height, closeTo(50, .001));
    expect(t.getSize(logo).width, closeTo(50 * 1375 / 1380, .001));
    expect(t.getCenter(logo).dx, closeTo(63.8, .001));
    expect(t.getCenter(logo).dy, closeTo(292.8, .001));
    expect(t.getTopLeft(flumetro).dx, closeTo(117, .001));
    expect(t.getTopLeft(flumetro).dy, closeTo(241, .001));
    expect(t.getTopLeft(phone).dy, closeTo(301, .001));
    expect(t.widget<Text>(flumetro).style?.fontSize, closeTo(66, .001));
    expect(t.getTopLeft(progress).dy, closeTo(400, .001));
    await t.pump(const Duration(milliseconds: 500));
    expect(alpha(progress), 0);
    await t.pump(const Duration(milliseconds: 166));
    expect(find.byType(Splashscreen), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1));
    await t.pumpAndSettle();
    expect(find.byType(Splashscreen), findsNothing);
    expect(
      t.widget<LauncherPage>(find.byType(LauncherPage)).startMenuColumns,
      6,
    );
    expect(Navigator.canPop(t.element(find.byType(LauncherPage))), isFalse);
  });
  testWidgets('disposing the splash cancels its handoff', (t) async {
    await t.pumpWidget(const MetroApp(home: Splashscreen()));
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
    expect(t.takeException(), isNull);
  });
}
