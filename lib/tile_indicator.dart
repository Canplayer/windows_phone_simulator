part of 'start_menu.dart';

// WP8.1 ShellControls.dll 0x100082a4 selects en-US string 10005 above
// 99. The final glyph is U+207A (superscript plus).
const _overflowBadge = '99⁺';

class MetroIconCountIndicator extends StatefulWidget {
  final Widget icon;
  final int? count;
  final bool withContent, alignTop;

  const MetroIconCountIndicator({
    super.key,
    required this.icon,
    this.count,
    this.withContent = false,
    this.alignTop = false,
  });

  @override
  State<MetroIconCountIndicator> createState() =>
      _MetroIconCountIndicatorState();
}

class _MetroIconCountIndicatorState extends State<MetroIconCountIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _numberAnimation;
  int _fromCount = 0;
  int _toCount = 0;
  int _steps = 0;
  bool _modern = false;
  bool _visible = true;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _modern = StartTileMetrics.of(context).modern;
    _visible =
        TickerMode.valuesOf(context).enabled &&
        (_LiveTileFaceVisibility.of(context)?.active ?? true);
    if (!_visible) {
      _numberAnimation.stop();
      _steps = 0;
    }
  }

  int _normalize(int? count) => (count ?? 0).clamp(0, 999);

  @override
  void initState() {
    super.initState();
    _numberAnimation = AnimationController(vsync: this, value: 1);
    _toCount = _normalize(widget.count);
  }

  double get _numberTime =>
      _numberAnimation.value * (_numberAnimation.duration?.inMilliseconds ?? 0);

  int _countAt(double time) {
    if (_steps == 0) return _toCount;
    final step = ((time - 450) / 250).floor() + 1;
    return (_fromCount +
            (_toCount - _fromCount) * step.clamp(0, _steps) / _steps)
        .round();
  }

  @override
  void didUpdateWidget(covariant MetroIconCountIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _normalize(widget.count);
    if (next == _toCount) return;
    _fromCount = _countAt(_numberTime);
    _toCount = next;
    // WP8.1 BadgeCountOrGlyph.NeedLayoutChange (0x584–0x5e9).
    final relayout =
        _modern &&
        (_fromCount == 0 ||
            next == 0 ||
            _fromCount.toString().length != next.toString().length);
    _steps = relayout || !_visible ? 0 : (_toCount - _fromCount).clamp(0, 4);
    if (_steps == 0) {
      _numberAnimation.stop();
      return;
    }
    _numberAnimation.duration = Duration(
      milliseconds: 450 + (_steps - 1) * 250 + 800,
    );
    _numberAnimation.forward(from: 0);
  }

  (double, double) _numberPose(double elapsedMs) {
    if (_steps == 0 || elapsedMs < 420) return (0, 1);
    final lastChange = 450.0 + (_steps - 1) * 250;
    final nextChange = math.min(
      lastChange,
      450.0 + math.max(0, ((elapsedMs - 420) / 250).floor()) * 250,
    );
    final t = elapsedMs - nextChange;
    if (t < 0) {
      final progress = ((t + 30) / 30).clamp(0.0, 1.0);
      return (90 * const UixLog(10).transform(progress), 1 - progress);
    }
    const curve = UixSCurve(10);
    if (t < 30) return (-70, t / 30);
    if (t < 250) return (-70 + 115 * curve.transform((t - 30) / 220), 1);
    if (t < 500) return (45 - 60 * curve.transform((t - 250) / 250), 1);
    if (t < 800) return (-15 + 15 * curve.transform((t - 500) / 300), 1);
    return (0, 1);
  }

  @override
  void dispose() {
    _numberAnimation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = StartTileMetrics.of(context);
    final compact = m.small || widget.withContent;
    final limit = m.iconLimit(compact) * uixScale;
    return AnimatedBuilder(
      animation: _numberAnimation,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: limit, maxHeight: limit),
        child: IconTheme.merge(
          data: IconThemeData(size: limit, color: Colors.white),
          child: widget.icon,
        ),
      ),
      builder: (context, child) {
        final count = _countAt(_numberTime);
        final (angle, opacity) = _numberPose(_numberTime);
        // MetroIconCountIndicator 0x1eb / 0x283: >= 10 small, >= 100 medium.
        final inset = m.small ? count >= 10 : !m.wide && count >= 100;
        return Padding(
          padding: EdgeInsets.only(
            left: inset ? (m.dense ? 8 : 12) * uixScale : 0,
          ),
          child: Align(
            alignment: widget.withContent
                ? Alignment.bottomRight
                : widget.alignTop
                ? Alignment.topCenter
                : Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: widget.withContent
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.center,
                children: [
                  child!,
                  if (count > 0) ...[
                    SizedBox(width: m.numberGap(compact) * uixScale),
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: widget.withContent
                            ? (m.dense ? 9 : 12) * uixScale
                            : 0,
                      ),
                      child: Opacity(
                        opacity: opacity,
                        child: GlobalPerspective(
                          enabled: opacity < 1,
                          child: Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.rotationX(angle * math.pi / 180),
                            child: UixText(
                              m.modern && count > 99
                                  ? _overflowBadge
                                  : '$count',
                              boundsType: UixTextBounds.tight,
                              maxLines: 1,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: uixFontSize(m.numberFont(m.small)),
                                fontWeight: UixFontWeight.semiBold,
                                letterSpacing:
                                    (m.small || m.dense ? -1 : -1.5) * uixScale,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Flip and Cycle use the shell's separate top-right notification circle.
class NotificationIndicator extends StatelessWidget {
  const NotificationIndicator({super.key, required this.count});
  final int count;
  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    final m = StartTileMetrics.of(context);
    final plus = m.modern && count > 99;
    final shift = plus || count == 2 || count == 3 || count == 9;
    return Align(
      alignment: Alignment.topRight,
      child: Padding(
        padding: EdgeInsets.only(
          top: m.margin * uixScale,
          right: m.margin * uixScale,
        ),
        child: SizedBox.square(
          dimension: (m.dense ? 25 : 37) * uixScale,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                '$startAssets/notification_circle.png',
                fit: BoxFit.fill,
              ),
              Center(
                child: Padding(
                  padding: EdgeInsets.only(left: shift ? 2 * uixScale : 0),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: UixText(
                      plus ? _overflowBadge : '${count.clamp(1, 99)}',
                      boundsType: const UixTextBounds(
                        alignToAscender: true,
                        alignToBaseline: true,
                      ),
                      style: TextStyle(
                        color: Colors.black,
                        fontSize: uixFontSize(m.dense ? 11.5 : 17),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
