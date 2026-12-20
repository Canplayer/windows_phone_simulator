import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:windows_phone_simulator/app_registry.dart';
import 'package:windows_phone_simulator/apps/swipepagedemo/swipepagedemo.dart';
import 'package:windows_phone_simulator/demo_page.dart';
import 'package:windows_phone_simulator/start_menu.dart';

const _front = ValueKey('front');
const _back = ValueKey('back');

Widget _tile(FlipStyle style, {bool enabled = true}) => MaterialApp(
  home: Center(
    child: LiveTile.custom(
      flipStyle: style,
      enableLiveTile: enabled,
      children: const [
        ColoredBox(key: _front, color: Colors.blue),
        ColoredBox(key: _back, color: Colors.red),
      ],
    ),
  ),
);

T _ancestor<T extends Widget>(WidgetTester tester, Key face) => tester
    .element(find.byKey(face, skipOffstage: false))
    .findAncestorWidgetOfExactType<T>()!;

double _opacity(WidgetTester tester, Key face) =>
    _ancestor<Opacity>(tester, face).opacity;

void _expectAngle(WidgetTester tester, Key face, double degrees) {
  final matrix = _ancestor<Transform>(tester, face).transform;
  final radians = degrees * math.pi / 180;
  expect(matrix.entry(1, 1), closeTo(math.cos(radians), 1e-7));
  expect(matrix.entry(2, 1), closeTo(math.sin(radians), 1e-7));
}

void main() {
  testWidgets('smooth flip uses two faces and a 0.5 ms alpha handoff', (
    tester,
  ) async {
    await tester.pumpWidget(_tile(FlipStyle.smooth));
    await tester.pump(const Duration(milliseconds: 6999));
    _expectAngle(tester, _front, 0);
    expect(_opacity(tester, _back), 0);
    await tester.pump(const Duration(milliseconds: 5401));
    await tester.pump(const Duration(milliseconds: 125));
    _expectAngle(tester, _front, 90 * (math.sqrt(10) - 1) / 9);
    _expectAngle(tester, _back, -90);
    await tester.pump(const Duration(microseconds: 125250));
    _expectAngle(tester, _front, 90);
    expect(_opacity(tester, _front), closeTo(.5, .00001));
    expect(_opacity(tester, _back), closeTo(.5, .00001));
    await tester.pump(const Duration(microseconds: 249750));
    _expectAngle(tester, _back, -90 / (1 + math.sqrt(150)));
    await tester.pump(const Duration(milliseconds: 250));
    _expectAngle(tester, _back, 0);
    expect(_opacity(tester, _back), 1);
    expect(_opacity(tester, _front), 0);
  });

  testWidgets('overshoot crosses zero twice before the new face settles', (
    tester,
  ) async {
    await tester.pumpWidget(_tile(FlipStyle.overshoot));
    await tester.pump(const Duration(milliseconds: 12400));
    await tester.pump(const Duration(microseconds: 80500));
    final progress = (1 - math.pow(10, -80.5 / 367)) / .9;
    _expectAngle(tester, _front, 215 * progress);
    _expectAngle(tester, _back, -180 + 215 * progress);
    expect(_opacity(tester, _front), closeTo(.5, .00001));
    expect(_opacity(tester, _back), closeTo(.5, .00001));
    await tester.pump(const Duration(microseconds: 286500));
    _expectAngle(tester, _front, 215);
    _expectAngle(tester, _back, 35);
    expect(_opacity(tester, _back), 1);
    await tester.pump(const Duration(milliseconds: 466));
    _expectAngle(tester, _back, -6);
    await tester.pump(const Duration(milliseconds: 417));
    _expectAngle(tester, _back, 0);
  });

  testWidgets('windup turns the old face backwards before handing off', (
    tester,
  ) async {
    await tester.pumpWidget(_tile(FlipStyle.windup));
    await tester.pump(const Duration(milliseconds: 12400));
    await tester.pump(const Duration(milliseconds: 125));
    _expectAngle(tester, _front, -15);
    _expectAngle(tester, _back, -210);
    await tester.pump(const Duration(milliseconds: 125));
    _expectAngle(tester, _front, -30);
    _expectAngle(tester, _back, -210);
    expect(_opacity(tester, _front), 1);
    await tester.pump(const Duration(microseconds: 167500));
    expect(_opacity(tester, _front), closeTo(.5, .00001));
    expect(_opacity(tester, _back), closeTo(.5, .00001));
    await tester.pump(const Duration(microseconds: 165500));
    _expectAngle(tester, _back, 20);
    expect(_opacity(tester, _back), 1);
    await tester.pump(const Duration(milliseconds: 334));
    _expectAngle(tester, _back, 0);
  });

  testWidgets('registered demo tiles use the shared native flip tracks', (
    tester,
  ) async {
    final registry = AppRegistry();
    addTearDown(registry.clear);
    DemoPage.register();
    SwipePageDemoApp.register();
    final tiles = registry.apps
        .map((app) => app.tile)
        .cast<LiveTile>()
        .toList();
    expect(tiles, hasLength(2));
    expect(tiles.map((tile) => tile.flipStyle), [null, null]);
    await tester.pumpWidget(MaterialApp(home: Row(children: tiles)));
    expect(find.byType(ReaderboardText), findsNothing);
    expect(find.text('左右滑动无限翻页 Demo'), findsNothing);
    await tester.pump(const Duration(milliseconds: 12400));
    await tester.pump(const Duration(milliseconds: 1251));
    expect(
      tester
          .widgetList<ReaderboardText>(find.byType(ReaderboardText))
          .map((text) => text.text),
      unorderedEquals(['左右滑动无限翻页 Demo', '一个通过注册中心自注册的 Demo 页面']),
    );
  });

  testWidgets('disabling an in-flight flip restores the first face', (
    tester,
  ) async {
    await tester.pumpWidget(_tile(FlipStyle.overshoot));
    await tester.pump(const Duration(milliseconds: 12400));
    await tester.pump(const Duration(milliseconds: 367));
    expect(_opacity(tester, _back), 1);
    await tester.pumpWidget(_tile(FlipStyle.overshoot, enabled: false));
    await tester.pump(const Duration(seconds: 25));
    expect(_opacity(tester, _front), 1);
    expect(_opacity(tester, _back), 0);
    _expectAngle(tester, _front, 0);
  });
}
