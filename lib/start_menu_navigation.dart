part of 'launcher.dart';

/// WP7 StartPage.TogglePaneArrow is outside the scrolling token list.
/// Its base image points left; the Start pane applies a 180-degree Z rotation.
class _Wp7PaneArrow extends StatefulWidget {
  const _Wp7PaneArrow({
    super.key,
    required this.pane,
    required this.pageScroll,
    required this.visible,
    required this.onPressed,
    required this.inAppTransition,
  });
  final int pane;
  final ScrollController pageScroll;
  final bool inAppTransition;
  final bool visible;
  final VoidCallback onPressed;
  @override
  State<_Wp7PaneArrow> createState() => _Wp7PaneArrowState();
}

class _Wp7PaneArrowState extends State<_Wp7PaneArrow>
    with TickerProviderStateMixin {
  late final _show = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    reverseDuration: const Duration(milliseconds: 100),
  );
  late final _hint = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );

  bool _transitionShow = true;
  Timer? _hintDelay;

  void hint() {
    if (widget.visible && widget.pane == 0) _hint.forward(from: 0);
  }

  @override
  void initState() {
    super.initState();
    if (widget.visible) {
      _show.forward();
      _hintDelay = Timer(const Duration(milliseconds: 250), hint);
    }
  }

  @override
  void didUpdateWidget(_Wp7PaneArrow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible == oldWidget.visible) return;
    if (widget.visible) {
      _transitionShow = oldWidget.inAppTransition;
      _show.duration = Duration(milliseconds: _transitionShow ? 300 : 200);
      _show.forward(from: 0);
      if (_transitionShow && widget.pane == 0) {
        _hintDelay?.cancel();
        _hintDelay = Timer(const Duration(milliseconds: 250), hint);
      }
    } else {
      _hintDelay?.cancel();
      _show.reverse();
      _hint.reset();
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final left = constraints.maxWidth - (24 + 43) * uixScale;
      return AnimatedBuilder(
        animation: widget.pageScroll,
        builder: (context, _) => Stack(
          clipBehavior: Clip.none,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(end: left),
              duration: const Duration(milliseconds: 400),
              curve: const UixEaseIn(10, .5),
              builder: (context, x, child) => Positioned(
                left:
                    x -
                    (widget.pageScroll.hasClients
                        ? widget.pageScroll.offset
                        : 0) -
                    20 * uixScale,
                top: 73 * uixScale,
                child: child!,
              ),
              child: AnimatedBuilder(
                animation: Listenable.merge([_show, _hint]),
                builder: (context, child) {
                  // ArrowShowBase holds alpha at zero through 250 ms, then reveals
                  // over 50 ms. ArrowNonTransitionShow uses 200 ms without the hold.
                  final ms = _show.value * 300;
                  final alpha = _show.status == AnimationStatus.reverse
                      ? 1 - const UixEaseIn(10, .5).transform(1 - _show.value)
                      : const UixEaseIn(10, .5).transform(
                          _transitionShow
                              ? ((ms - 250) / 50).clamp(0.0, 1.0)
                              : _show.value,
                        );
                  final time = _hint.value * 450;
                  final dx = time < 150
                      ? 35 * const UixExp(10).transform(time / 150)
                      : 35 *
                            (1 -
                                const UixLog(10).transform(
                                  ((time - 150) / 300).clamp(0.0, 1.0),
                                ));
                  return IgnorePointer(
                    ignoring: !widget.visible || alpha == 0,
                    child: Opacity(
                      opacity: alpha,
                      child: Transform.translate(
                        offset: Offset(
                          _hint.isAnimating ? dx * uixScale : 0,
                          0,
                        ),
                        child: child,
                      ),
                    ),
                  );
                },
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: widget.pane == 0 ? math.pi : 0),
                  duration: const Duration(milliseconds: 400),
                  curve: const UixLog(10),
                  builder: (context, radians, child) =>
                      Transform.rotate(angle: radians, child: child),
                  child: Semantics(
                    label: widget.pane == 0 ? 'All apps' : 'Back to Start',
                    button: true,
                    onTap: widget.onPressed,
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: widget.onPressed,
                      child: Padding(
                        padding: const EdgeInsets.all(20 * uixScale),
                        child: Image.asset(
                          'images/wp7_start/arrow.png',
                          width: 43 * uixScale,
                          height: 43 * uixScale,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  @override
  void dispose() {
    _hintDelay?.cancel();
    _show.dispose();
    _hint.dispose();
    super.dispose();
  }
}

class _Wp7SearchButton extends StatelessWidget {
  const _Wp7SearchButton({required this.onPressed});
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Search apps',
    button: true,
    onTap: onPressed,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          26 * uixScale,
          12 * uixScale,
          29 * uixScale,
          29 * uixScale,
        ),
        child: Image.asset(
          'images/wp7_start/search.png',
          width: 43 * uixScale,
          height: 43 * uixScale,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    ),
  );
}
