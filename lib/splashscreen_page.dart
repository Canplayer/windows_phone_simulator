import 'package:metro_ui/widgets/wp7_startup_animation.dart';

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:metro_ui/metro_page_push.dart';
import 'package:metro_ui/page.dart';
import 'package:metro_ui/page_scaffold.dart';
import 'package:windows_phone_simulator/launcher.dart';

/// WP7 ShellFrame!StartupShutdown.uix. The simulator supplies the shell's
/// ready signal at 2 s, preserving its previous cold-start wait.
class Splashscreen extends StatefulWidget {
  const Splashscreen({super.key, this.startMenuColumns = 4});

  final int startMenuColumns;

  @override
  State<Splashscreen> createState() => _SplashscreenState();
}

class _SplashscreenState extends State<Splashscreen> {
  final _scaffoldKey = GlobalKey<MetroPageScaffoldState>();
  @override
  Widget build(BuildContext context) => MetroPageScaffold(
    key: _scaffoldKey,
    useMaterialSurface: false,
    backgroundColor: const Color(0xff000000),
    disableDefaultPushAnimation: true,
    disableDefaultPushNextAnimation: true,
    body: Wp7StartupAnimation(
      onCompleted: () {
        metroPagePushAndRemoveUntil(
          context,
          scaffoldKey: _scaffoldKey,
          MetroPageRoute<void>(
            builder: (_) =>
                LauncherPage(startMenuColumns: widget.startMenuColumns),
          ),
        );
      },
      layerBuilder: (_, layer, scale) => layer.position(scale),
    ),
  );
}

extension on Wp7StartupLayer {
  Widget position(double scale) =>
      // Preserve the original centered 330 × 128 Flumetro composition
      // at 384 × 640. Only the surrounding track uses WP design units.
      Positioned(
        left: (27 + (this == Wp7StartupLayer.jewel ? 0 : 90)) * scale / .8,
        top:
            (256 +
                switch (this) {
                  Wp7StartupLayer.jewel => 0,
                  Wp7StartupLayer.title => -15,
                  Wp7StartupLayer.subtitle => 45,
                }) *
            scale /
            .8,
        child: _artwork(scale / .8),
      );
  Widget _artwork(double factor) {
    if (this == Wp7StartupLayer.jewel) {
      return SizedBox.square(
        dimension: 73.6 * factor,
        child: ColoredBox(
          color: const Color(0xffe51400),
          child: Center(
            child: SvgPicture.asset(
              'images/icons/flutter.svg',
              width: 50 * factor,
              height: 50 * factor,
              colorFilter: const ColorFilter.mode(
                Color(0xffffffff),
                BlendMode.srcIn,
              ),
            ),
          ),
        ),
      );
    }
    return SizedBox(
      width: (this == Wp7StartupLayer.title ? 240 : 200) * factor,
      child: FittedBox(
        alignment: Alignment.topLeft,
        fit: BoxFit.scaleDown,
        child: Text(
          this == Wp7StartupLayer.title ? 'Flumetro' : 'Phone',
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            color: const Color(0xffffffff),
            fontSize: 66 * factor,
            fontWeight: FontWeight.w400,
            letterSpacing: -3 * factor,
          ),
        ),
      ),
    );
  }
}
