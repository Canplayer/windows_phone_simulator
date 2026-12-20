part of 'start_menu.dart';

/// The staggered entrance for a flip tile's back text.
///
/// Put this inside a [LiveTile] face to replay it when that face is selected.
/// The default line limit is for a medium tile. Use three lines on a wide tile.
class ReaderboardText extends StatefulWidget {
  const ReaderboardText(this.text, {super.key, this.maxLines = 4, this.style})
    : assert(maxLines > 0);

  final String text;
  final int maxLines;
  final TextStyle? style;

  @override
  State<ReaderboardText> createState() => _ReaderboardTextState();
}

class _ReaderboardTextState extends State<ReaderboardText>
    with SingleTickerProviderStateMixin {
  final _paragraph = TextPainter();
  late final _clock = AnimationController(vsync: this);
  bool _presented = false;

  Duration get _duration =>
      Duration(milliseconds: 650 + 60 * (widget.maxLines - 1));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final face = _LiveTileFaceVisibility.of(context);
    final presented = face?.active ?? true;
    final enabled = face?.animationsEnabled ?? true;
    if (!enabled || !presented) {
      _clock.stop();
      if (!enabled) _clock.value = 1;
    } else if (!_presented) {
      _play();
    }
    _presented = presented && enabled;
  }

  @override
  void didUpdateWidget(ReaderboardText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_presented &&
        (oldWidget.text != widget.text ||
            oldWidget.maxLines != widget.maxLines)) {
      _play();
    }
  }

  void _play() {
    _clock.duration = _duration;
    _clock.forward(from: 0);
  }

  @override
  void dispose() {
    _clock.dispose();
    _paragraph.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.text.isEmpty) return const SizedBox.shrink();

    final defaults = DefaultTextStyle.of(context).style;
    final style = defaults
        .copyWith(
          color: Colors.white,
          fontSize: uixFontSize(StartTileMetrics.of(context).dense ? 16.8 : 24),
          fontWeight: UixFontWeight.normal,
        )
        .merge(widget.style);
    _paragraph
      ..text = TextSpan(text: widget.text, style: style)
      ..textDirection = Directionality.of(context)
      ..textScaler = MediaQuery.textScalerOf(context)
      ..locale = Localizations.maybeLocaleOf(context)
      ..maxLines = widget.maxLines;

    return LayoutBuilder(
      builder: (context, constraints) {
        _paragraph.layout(
          minWidth: constraints.minWidth,
          maxWidth: constraints.maxWidth,
        );
        final lines = _paragraph.computeLineMetrics();
        return Semantics(
          label: widget.text,
          child: SizedBox(
            width: _paragraph.width,
            height: _paragraph.height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final (index, line) in lines.indexed)
                  Positioned(
                    left: line.left,
                    top: line.baseline - line.ascent,
                    width: line.width,
                    height: line.ascent + line.descent,
                    child: AnimatedBuilder(
                      animation: _clock,
                      child: CustomPaint(
                        painter: _ReaderboardLine(
                          _paragraph,
                          Offset(-line.left, line.ascent - line.baseline),
                        ),
                      ),
                      builder: (context, child) {
                        final elapsed = _clock.value * _duration.inMilliseconds;
                        final time = elapsed - 300 - index * 60;
                        final opacity = (time / 10).clamp(0.0, 1.0);
                        final progress = const UixLog(150)
                            .transform((time / 350).clamp(0.0, 1.0));
                        return Opacity(
                          opacity: opacity,
                          child: Transform(
                            alignment: Alignment.centerLeft,
                            transform: Matrix4.rotationX(
                              -(1 - progress) * math.pi / 4,
                            ),
                            child: child,
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ReaderboardLine extends CustomPainter {
  const _ReaderboardLine(this.paragraph, this.offset);

  final TextPainter paragraph;
  final Offset offset;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    paragraph.paint(canvas, offset);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ReaderboardLine oldDelegate) => true;
}

/// Two-sided message tile. Its back shows the message first and slides to the
/// photo when both are provided. A lone message or photo stays in place.
class MessageFlipTile extends StatelessWidget {
  const MessageFlipTile({
    super.key,
    required this.front,
    this.photo,
    this.title = '',
    this.message = '',
    this.footer = '',

    this.flipStyle,
    this.enableLiveTile = true,
  });

  final Widget front;
  final Widget? photo;
  final String title, message, footer;

  final FlipStyle? flipStyle;
  final bool enableLiveTile;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: StartTileMetrics.of(context).width * uixScale,
    height: StartTileMetrics.of(context).height * uixScale,
    child: _FlipTile(
      message: true,
      flipStyle: flipStyle,
      enableLiveTile: enableLiveTile,
      children: [
        front,
        if (photo != null || title.isNotEmpty || message.isNotEmpty)
          _MessageTileFace(
            photo: photo,
            title: title,
            message: message,
            footer: footer,
            size: StartTileMetrics.of(context).size,
          ),
      ],
    ),
  );
}

class _MessageTileFace extends StatefulWidget {
  const _MessageTileFace({
    required this.photo,
    required this.title,
    required this.message,
    required this.footer,
    required this.size,
  });

  final Widget? photo;
  final String title, message, footer;
  final TileSize size;
  bool get hasText => title.isNotEmpty || message.isNotEmpty;

  @override
  State<_MessageTileFace> createState() => _MessageTileFaceState();
}

class _MessageTileFaceState extends State<_MessageTileFace>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 15),
  );
  bool _presented = false;
  bool get _hasBoth => widget.hasText && widget.photo != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final face = _LiveTileFaceVisibility.of(context)!;
    _presented = face.active && face.animationsEnabled;
    _syncAnimation();
  }

  @override
  void didUpdateWidget(_MessageTileFace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.hasText && oldWidget.photo != null) != _hasBoth) {
      _clock.reset();
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    if (_presented && _hasBoth) {
      if (!_clock.isAnimating) {
        _clock.reset();
        _clock.repeat();
      }
    } else {
      _clock.stop();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  double _photoProgress(double seconds) {
    const curve = UixLog(150);
    if (seconds < 6) return 0;
    if (seconds < 7) return curve.transform(seconds - 6);
    if (seconds < 10) return 1;
    if (seconds < 11) return 1 - curve.transform(seconds - 10);
    return 0;
  }

  Widget _messagePanel() {
    final metrics = StartTileMetrics.of(context);
    final style = TextStyle(
      fontSize: uixFontSize(metrics.bodyFont),
      color: Colors.white,
    );
    return Padding(
      padding: EdgeInsets.only(
        left: metrics.margin * uixScale,
        top: metrics.margin * uixScale,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.title.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(
                bottom:
                    (metrics.dense
                        ? 8
                        : metrics.modern
                        ? 10
                        : 8) *
                    uixScale,
              ),
              child: UixText(
                widget.title,
                boundsType: UixTextBounds.tight,
                style: style,
                maxLines: 1,
              ),
            ),
          Expanded(
            child: UixText(
              widget.message,
              boundsType: UixTextBounds.tight,
              style: style,
              maxLines:
                  (widget.size == TileSize.small ? 5 : 6) -
                  (widget.title.isNotEmpty ? 1 : 0),
            ),
          ),
          if (widget.footer.isNotEmpty)
            Padding(
              padding: EdgeInsets.symmetric(
                vertical: metrics.margin * uixScale,
              ),
              child: UixText(
                widget.footer,
                boundsType: UixTextBounds.tight,
                style: style.copyWith(fontWeight: UixFontWeight.semiBold),
                maxLines: 1,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photo;
    if (!widget.hasText) return photo ?? const SizedBox.shrink();
    final text = _messagePanel();
    if (photo == null) return ClipRect(child: text);

    return ClipRect(
      child: AnimatedBuilder(
        animation: _clock,
        builder: (context, _) {
          final photoProgress = _photoProgress(_clock.value * 15);
          return Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              FractionalTranslation(
                translation: Offset(0, -photoProgress),
                child: text,
              ),
              FractionalTranslation(
                translation: Offset(0, 1 - photoProgress),
                child: photo,
              ),
            ],
          );
        },
      ),
    );
  }
}
