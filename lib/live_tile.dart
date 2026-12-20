part of 'start_menu.dart';

typedef _RotationKey = (double milliseconds, double degrees, Curve curve);

/// Paired show and hide tracks from ShellControls FlipTile.uix.
enum FlipStyle {
  smooth(
    250,
    250.5,
    [(0, -90, Curves.linear), (250, -90, UixLog(150)), (750, 0, Curves.linear)],
    [(0, 0, UixExp(10)), (250, 90, Curves.linear)],
  ),
  overshoot(
    80,
    81,
    [
      (0, -180, UixLog(10)),
      (367, 35, UixSCurve(10)),
      (833, -6, UixSCurve(10)),
      (1250, 0, Curves.linear),
    ],
    [(0, 0, UixLog(10)), (367, 215, Curves.linear)],
  ),
  windup(
    417,
    418,
    [
      (0, -210, Curves.linear),
      (250, -210, UixSCurve(10)),
      (583, 20, UixSCurve(10)),
      (917, 0, Curves.linear),
    ],
    [
      (0, 0, UixSCurve(10)),
      (250, -30, UixSCurve(10)),
      (583, 200, Curves.linear),
    ],
  );

  const FlipStyle(this._fadeStart, this._fadeEnd, this._show, this._hide);

  final double _fadeStart, _fadeEnd;
  final List<_RotationKey> _show, _hide;

  Duration get _duration => Duration(milliseconds: _show.last.$1.round());

  double _incomingOpacity(double milliseconds) =>
      ((milliseconds - _fadeStart) / (_fadeEnd - _fadeStart)).clamp(0.0, 1.0);

  double _rotationAt(double milliseconds, {required bool incoming}) {
    final keys = incoming ? _show : _hide;
    for (var i = 1; i < keys.length; i++) {
      final (start, from, curve) = keys[i - 1];
      final (end, to, _) = keys[i];
      if (milliseconds <= end) {
        final progress = ((milliseconds - start) / (end - start)).clamp(
          0.0,
          1.0,
        );
        return (from + (to - from) * curve.transform(progress)) * math.pi / 180;
      }
    }
    return keys.last.$2 * math.pi / 180;
  }
}

class _FlipTile extends StatefulWidget {
  const _FlipTile({
    required this.children,
    this.flipStyle,
    this.enableLiveTile = true,
    this.message = false,
    this.backgroundColor,
  });
  final List<Widget> children;
  final Color? backgroundColor;
  final FlipStyle? flipStyle;
  final bool enableLiveTile, message;
  @override
  State<_FlipTile> createState() => _FlipTileState();
}

class _FlipTileState extends State<_FlipTile>
    with SingleTickerProviderStateMixin {
  static final _random = math.Random();
  static int _delayPhase = 0;

  late final AnimationController _controller;
  late final FlipStyle _defaultStyle;
  late final Duration _flipInterval;

  int _currentIndex = 0;
  FlipStyle? _activeStyle;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _defaultStyle = FlipStyle.values[_random.nextInt(FlipStyle.values.length)];
    if (widget.message) {
      _flipInterval = const Duration(milliseconds: 14500);
    } else {
      // TemplateFlip: 7000 ms + trunc(0.75 × phase × 800 ms).
      _delayPhase = (_delayPhase + 1 + _random.nextInt(3)) % 10;
      _flipInterval = Duration(milliseconds: 7000 + 600 * _delayPhase);
    }
    _controller = AnimationController(vsync: this)
      ..addStatusListener(_finishFlip);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTimer();
  }

  void _syncTimer() {
    if (!widget.enableLiveTile ||
        widget.children.length < 2 ||
        !TickerMode.valuesOf(context).enabled ||
        !(_LiveTileFaceVisibility.of(context)?.active ?? true)) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    _timer ??= Timer.periodic(_flipInterval, _flip);
  }

  void _flip(Timer timer) {
    if (_controller.isAnimating) return;
    final style = widget.flipStyle ?? _defaultStyle;
    _activeStyle = style;
    _controller.duration = style._duration;
    _controller.forward(from: 0);
  }

  void _finishFlip(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    setState(() {
      _currentIndex = (_currentIndex + 1) % widget.children.length;
      _activeStyle = null;
    });
  }

  @override
  void didUpdateWidget(_FlipTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.children.length != widget.children.length ||
        oldWidget.enableLiveTile != widget.enableLiveTile) {
      _timer?.cancel();
      _timer = null;
      _activeStyle = null;
      _controller.reset();
      _currentIndex = 0;
      _syncTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final faces = [
      for (final child in widget.children)
        _TileSurface(color: widget.backgroundColor, child: child),
    ];
    return faces.length == 1
        ? faces.single
        : faces.isEmpty
        ? const SizedBox.shrink()
        : AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final style = _activeStyle;
              final milliseconds =
                  _controller.value * (style?._duration.inMilliseconds ?? 0);
              final fade = style?._incomingOpacity(milliseconds) ?? 0.0;
              final nextIndex = (_currentIndex + 1) % faces.length;
              return Stack(
                fit: StackFit.expand,
                children: [
                  for (var i = 0; i < faces.length; i++)
                    _buildFace(
                      faces[i],
                      style,
                      milliseconds,
                      incoming: i != _currentIndex,
                      active: i == (style == null ? _currentIndex : nextIndex),
                      opacity: i == _currentIndex
                          ? 1 - fade
                          : (i == nextIndex ? fade : 0),
                    ),
                ],
              );
            },
          );
  }

  Widget _buildFace(
    Widget face,
    FlipStyle? style,
    double milliseconds, {
    required bool incoming,
    required bool active,
    required double opacity,
  }) {
    // Use both native faces at the Alpha handoff. Preserve each face's state
    // across frames, including while it is offstage.
    final rotation = style?._rotationAt(milliseconds, incoming: incoming) ?? 0;
    return Offstage(
      offstage: opacity == 0,
      child: IgnorePointer(
        ignoring: opacity < .5,
        child: Opacity(
          opacity: opacity,
          child: GlobalPerspective(
            enabled: rotation != 0 && opacity > 0 && opacity < 1,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.rotationX(rotation),
              child: _LiveTileFaceVisibility(
                active: active,
                animationsEnabled: widget.enableLiveTile,
                child: face,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Visibility follows the native face switch at the start of a flip, before
/// the alpha handoff. The outgoing face can still paint its last pose.
class _LiveTileFaceVisibility extends InheritedWidget {
  const _LiveTileFaceVisibility({
    required this.active,
    required this.animationsEnabled,
    required super.child,
  });

  final bool active;
  final bool animationsEnabled;

  static _LiveTileFaceVisibility? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_LiveTileFaceVisibility>();

  @override
  bool updateShouldNotify(_LiveTileFaceVisibility oldWidget) =>
      active != oldWidget.active ||
      animationsEnabled != oldWidget.animationsEnabled;
}
