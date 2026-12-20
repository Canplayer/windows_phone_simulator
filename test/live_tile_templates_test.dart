import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metro_ui/animations.dart';
import 'package:windows_phone_simulator/start_menu.dart';

const _photo = ValueKey('message-photo');

Offset _translation(WidgetTester tester, Finder finder) => tester
    .element(finder)
    .findAncestorWidgetOfExactType<FractionalTranslation>()!
    .translation;

List<double> _lineOpacity(WidgetTester tester, {bool includeHidden = false}) =>
    tester
        .widgetList<Opacity>(
          find.descendant(
            of: find.byType(ReaderboardText, skipOffstage: !includeHidden),
            matching: find.byType(Opacity, skipOffstage: !includeHidden),
            skipOffstage: !includeHidden,
          ),
        )
        .map((line) => line.opacity)
        .toList();

void main() {
  testWidgets('readerboard lines start at 300 ms and 360 ms', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(width: 200, child: ReaderboardText('AA\nBB')),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 305));
    expect(_lineOpacity(tester), [closeTo(.5, .001), 0]);
    await tester.pump(const Duration(milliseconds: 60));
    expect(_lineOpacity(tester), [1, closeTo(.5, .001)]);
    await tester.pump(const Duration(milliseconds: 350));
    expect(_lineOpacity(tester), [1, 1]);
  });

  testWidgets('readerboard starts from its own flip, and replays on return', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: LiveTile.custom(
            flipStyle: FlipStyle.smooth,
            children: [Text('Front'), ReaderboardText('AA\nBB')],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 6999));
    expect(_lineOpacity(tester, includeHidden: true), [0, 0]);

    final flipClock =
        tester
                .widget<AnimatedBuilder>(
                  find
                      .descendant(
                        of: find.bySubtype<LiveTile>(),
                        matching: find.byType(AnimatedBuilder),
                      )
                      .first,
                )
                .animation
            as AnimationController;
    var intervalMs = 7000;
    await tester.pump(const Duration(milliseconds: 1));
    while (!flipClock.isAnimating && intervalMs < 12400) {
      await tester.pump(const Duration(milliseconds: 600));
      intervalMs += 600;
    }
    expect(flipClock.isAnimating, isTrue);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 305));
    expect(_lineOpacity(tester), [closeTo(.5, .001), 0]);
    await tester.pump(const Duration(milliseconds: 525));
    expect(_lineOpacity(tester), [1, 1]);

    // The same interval drives both later flips.
    await tester.pump(Duration(milliseconds: intervalMs - 830));
    await tester.pump(const Duration(milliseconds: 751));
    expect(_lineOpacity(tester), isEmpty);
    await tester.pump(Duration(milliseconds: intervalMs - 751));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 305));
    expect(_lineOpacity(tester), [closeTo(.5, .001), 0]);
  });

  testWidgets('message face slides photo in after 6 s and out after 10 s', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: MessageFlipTile(
            front: Text('Front'),
            title: 'From',
            message: 'Read this first',
            photo: ColoredBox(key: _photo, color: Colors.blue),
            flipStyle: FlipStyle.smooth,
          ),
        ),
      ),
    );
    final photo = find.byKey(_photo, skipOffstage: false);
    final message = find.text('Read this first', skipOffstage: false);
    await tester.pump(const Duration(milliseconds: 14499));
    expect(find.text('Front'), findsOneWidget);
    expect(find.byKey(_photo), findsNothing);

    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    expect(_translation(tester, message), Offset.zero);
    expect(_translation(tester, photo), const Offset(0, 1));

    await tester.pump(const Duration(milliseconds: 500));
    final halfway = const UixLog(150).transform(.5);
    expect(_translation(tester, message).dy, closeTo(-halfway, .001));
    expect(_translation(tester, photo).dy, closeTo(1 - halfway, .001));

    await tester.pump(const Duration(milliseconds: 3500));
    expect(_translation(tester, message), const Offset(0, -1));
    expect(_translation(tester, photo), Offset.zero);

    await tester.pump(const Duration(milliseconds: 500));
    expect(_translation(tester, message).dy, closeTo(halfway - 1, .001));
    expect(_translation(tester, photo).dy, closeTo(halfway, .001));

    await tester.pump(const Duration(milliseconds: 500));
    expect(_translation(tester, message), Offset.zero);
    expect(_translation(tester, photo), const Offset(0, 1));
  });

  testWidgets('photo-only back remains static', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: MessageFlipTile(
            front: Text('Front'),
            photo: ColoredBox(key: _photo, color: Colors.blue),
            flipStyle: FlipStyle.smooth,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 14500));
    await tester.pump(const Duration(milliseconds: 750));
    expect(find.byKey(_photo), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(MessageFlipTile),
        matching: find.byType(FractionalTranslation),
      ),
      findsNothing,
    );
    final bounds = tester.getRect(find.byKey(_photo));
    await tester.pump(const Duration(seconds: 7));
    expect(tester.getRect(find.byKey(_photo)), bounds);
  });
}
