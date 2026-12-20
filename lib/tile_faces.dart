part of 'start_menu.dart';

class _TileScope extends InheritedWidget {
  const _TileScope({
    required this.size,
    required this.columns,
    required this.background,
    required super.child,
  });
  final TileSize size;
  final int columns;
  final Color? background;
  @override
  bool updateShouldNotify(_TileScope oldWidget) =>
      size != oldWidget.size ||
      columns != oldWidget.columns ||
      background != oldWidget.background;
}

/// WVGA design units. WP8's four-column shell has no dense resource table.
/// Six columns use WP8.1's 480x800s20/s30 tile metrics in both styles.
class StartTileMetrics {
  const StartTileMetrics._(this.size, this.dense, this.system, this.background);
  static StartTileMetrics of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_TileScope>();
    final system = MetroSystemThemeData.of(context);
    return StartTileMetrics._(
      scope?.size ?? TileSize.medium,
      scope?.columns == 6 && system.version != MetroDesignVersion.wp7,
      system,
      scope?.background ?? Theme.of(context).colorScheme.primary,
    );
  }

  final TileSize size;
  final bool dense;
  final MetroSystemThemeData system;
  final Color background;
  bool get small => size == TileSize.small;
  bool get wide => size == TileSize.wide;
  bool get classic => system.version == MetroDesignVersion.wp7;
  bool get modern => system.version == MetroDesignVersion.wp81;
  double get margin => dense ? 10 : 12;
  double get titleFont => small ? (dense ? 8.1 : 12) : (dense ? 12.4 : 15);
  double get bodyFont => dense ? 10.5 : 15;
  double get height => classic
      ? 173
      : small
      ? (dense ? 66 : 99)
      : (dense ? 144 : 210);
  double get width => wide
      ? (classic
            ? 358
            : dense
            ? 300
            : 432)
      : height;
  double iconLimit(bool compact) =>
      compact ? (dense ? 45 : 65) : (dense ? 84 : 126);
  double numberGap(bool compact) => compact ? (dense ? 6 : 8) : margin;
  double numberFont(bool compact) =>
      compact ? (dense ? 16.8 : 24) : (dense ? 33.6 : 48);
}

/// The launcher supplies size and density. Outside Start, tiles default to medium.
sealed class LiveTile extends StatelessWidget {
  const LiveTile._({
    super.key,
    this.title = '',
    this.backgroundColor,
    this.flipStyle,
    this.enableLiveTile = true,
  });
  final String title;
  final Color? backgroundColor;
  final FlipStyle? flipStyle;
  final bool enableLiveTile;
  const factory LiveTile.iconic({
    Key? key,
    required Widget icon,
    Widget? smallIcon,
    String title,
    String smallTitle,
    int count,
    Color? backgroundColor,
    String message,
    List<String> wideContent,
  }) = _IconicTile;
  const factory LiveTile.flip({
    Key? key,
    Widget? front,
    ImageProvider? backgroundImage,
    ImageProvider? smallBackgroundImage,
    ImageProvider? wideBackgroundImage,
    ImageProvider? backBackgroundImage,
    ImageProvider? wideBackBackgroundImage,
    String title,
    String backTitle,
    String backContent,
    String? wideBackContent,
    int count,
    Color? backgroundColor,
    FlipStyle? flipStyle,
    bool enableLiveTile,
  }) = _TemplateFlip;
  const factory LiveTile.cycle({
    Key? key,
    required List<ImageProvider> images,
    ImageProvider? smallBackgroundImage,
    String title,
    int count,
    Color? backgroundColor,
    bool enableLiveTile,
  }) = _TemplateCycle;
  const factory LiveTile.custom({
    Key? key,
    required List<Widget> children,
    String title,
    Color? backgroundColor,
    FlipStyle? flipStyle,
    bool enableLiveTile,
  }) = _CustomTile;

  Widget content(BuildContext context, StartTileMetrics m);
  @override
  Widget build(BuildContext context) {
    final m = StartTileMetrics.of(context);
    final body = content(context, m);
    // Flip faces carry their own background through the X rotation.
    final face = body is _FlipTile
        ? body
        : _TileSurface(color: backgroundColor, child: body);
    final canvas = Size(m.width * uixScale, m.height * uixScale);
    return SizedBox.fromSize(
      size: canvas,
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox.fromSize(size: canvas, child: face),
        ),
      ),
    );
  }
}

class _TileSurface extends StatelessWidget {
  const _TileSurface({required this.child, this.color});
  final Widget child;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final m = StartTileMetrics.of(context);
    final hc = m.system.highContrast;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: hc
            ? Border.all(color: Colors.white, width: 2 * uixScale)
            : null,
      ),
      child: ColoredBox(
        // A transparent canvas lets the Start background show between faces.
        color: hc && color?.a != 0 ? Colors.black : color ?? m.background,
        child: child,
      ),
    );
  }
}

class _TileTitle extends StatelessWidget {
  const _TileTitle(this.title, {this.iconic = false});
  final String title;
  final bool iconic;
  @override
  Widget build(BuildContext context) {
    final m = StartTileMetrics.of(context);
    final hc = m.system.highContrast;
    final pad = hc ? (m.dense ? 4.0 : 5.0) : 0.0;
    final bottom = iconic && !m.modern && !m.dense ? 11.0 : m.margin;
    return Positioned(
      left: (m.margin - pad) * uixScale,
      bottom: (bottom - pad) * uixScale,
      right:
          (iconic && m.wide && m.modern
              ? m.width - m.margin - (m.dense ? 165 : 238)
              : m.dense
              ? 5
              : 6) *
          uixScale,
      child: Align(
        alignment: Alignment.bottomLeft,
        child: ColoredBox(
          color: hc ? Colors.black : Colors.transparent,
          child: Padding(
            padding: EdgeInsets.all(pad * uixScale),
            child: UixText(
              title,
              maxLines: m.small ? 2 : 1,
              softWrap: m.small,
              overflow: TextOverflow.clip,
              boundsType: UixTextBounds.tight,
              style: TextStyle(
                color: Colors.white,
                fontSize: uixFontSize(m.titleFont),
                fontWeight: UixFontWeight.semiBold,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IconicTile extends LiveTile {
  const _IconicTile({
    super.key,
    required this.icon,
    this.smallIcon,
    super.title,
    this.smallTitle = '',
    this.count = 0,
    super.backgroundColor,
    this.message = '',
    this.wideContent = const [],
  }) : super._();
  final Widget icon;
  final Widget? smallIcon;
  final String smallTitle, message;
  final List<String> wideContent;
  final int count;
  @override
  Widget content(BuildContext context, StartTileMetrics m) {
    assert(wideContent.length <= 3);
    final caption = m.small ? smallTitle : title;
    final withContent =
        m.wide && wideContent.isNotEmpty && wideContent.first.isNotEmpty;
    final indicator = MetroIconCountIndicator(
      icon: (m.small || withContent) ? smallIcon ?? icon : icon,
      count: count,
      withContent: withContent,
      alignTop: m.small && caption.isNotEmpty,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        if (withContent) ...[
          Positioned(
            left: m.margin * uixScale,
            top: m.margin * uixScale,
            right: 0,
            bottom: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, line) in wideContent.take(3).indexed)
                  if (line.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(
                        bottom:
                            (i == 0
                                    ? (m.dense ? 5 : 6)
                                    : i == 1
                                    ? (m.dense ? 3 : 4)
                                    : 0) *
                                uixScale +
                            (i < 2 ? (m.dense ? 6 : 8) * uixScale : 0),
                      ),
                      child: UixText(
                        line,
                        maxLines:
                            i == 0 &&
                                (wideContent.length < 2 ||
                                    wideContent[1].isEmpty)
                            ? 2
                            : 1,
                        boundsType: UixTextBounds.tight,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: uixFontSize(
                            i == 0 ? (m.dense ? 19.9 : 24) : m.bodyFont,
                          ),
                          fontWeight: i == 0
                              ? UixFontWeight.normal
                              : UixFontWeight.semiBold,
                        ),
                      ),
                    ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.only(right: m.margin * uixScale),
            child: indicator,
          ),
        ] else
          indicator,
        if (!m.small && message.isNotEmpty)
          Positioned(
            top: (m.dense ? 11 : 14) * uixScale,
            right: (m.dense ? 9 : 10) * uixScale,
            child: UixText(
              message,
              maxLines: 1,
              boundsType: UixTextBounds.tight,
              style: TextStyle(
                color: Colors.white,
                fontSize: uixFontSize(m.dense ? 16.8 : 24),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        if (caption.isNotEmpty) _TileTitle(caption, iconic: true),
      ],
    );
  }
}

class _CustomTile extends LiveTile {
  const _CustomTile({
    super.key,
    required this.children,
    super.title,
    super.backgroundColor,
    super.flipStyle,
    super.enableLiveTile,
  }) : super._();
  final List<Widget> children;
  @override
  Widget content(BuildContext context, StartTileMetrics m) => _FlipTile(
    backgroundColor: backgroundColor,
    flipStyle: flipStyle,
    enableLiveTile: enableLiveTile,
    children: [
      for (final child in children)
        if (title.isEmpty || m.small)
          child
        else
          Stack(fit: StackFit.expand, children: [child, _TileTitle(title)]),
    ],
  );
}

class _TemplateFlip extends LiveTile {
  const _TemplateFlip({
    super.key,
    this.front,
    this.backgroundImage,
    this.smallBackgroundImage,
    this.wideBackgroundImage,
    this.backBackgroundImage,
    this.wideBackBackgroundImage,
    super.title,
    this.backTitle = '',
    this.backContent = '',
    this.wideBackContent,
    this.count = 0,
    super.backgroundColor,
    super.flipStyle,
    super.enableLiveTile,
  }) : super._();
  final Widget? front;
  final ImageProvider? backgroundImage,
      smallBackgroundImage,
      wideBackgroundImage,
      backBackgroundImage,
      wideBackBackgroundImage;
  final String backTitle, backContent;
  final String? wideBackContent;
  final int count;
  @override
  Widget content(BuildContext context, StartTileMetrics m) {
    final image = m.small
        ? smallBackgroundImage ?? backgroundImage
        : m.wide
        ? wideBackgroundImage ?? backgroundImage
        : backgroundImage;
    final back = m.wide
        ? wideBackBackgroundImage ?? backBackgroundImage
        : backBackgroundImage;
    final text = m.wide ? wideBackContent ?? backContent : backContent;
    return _FlipTile(
      backgroundColor: backgroundColor,
      flipStyle: flipStyle,
      enableLiveTile: enableLiveTile,
      children: [
        Stack(
          fit: StackFit.expand,
          children: [
            if (image != null) Image(image: image, fit: BoxFit.cover),
            if (front != null) front!,
            if (!m.small && title.isNotEmpty) _TileTitle(title),
            if (count > 0) NotificationIndicator(count: count),
          ],
        ),
        if (!m.small &&
            (back != null || backTitle.isNotEmpty || text.isNotEmpty))
          Stack(
            fit: StackFit.expand,
            children: [
              if (back != null) Image(image: back, fit: BoxFit.cover),
              if (text.isNotEmpty)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    m.margin * uixScale,
                    m.margin * uixScale,
                    0,
                    (backTitle.isEmpty ? 0 : 3 * m.margin) * uixScale,
                  ),
                  child: ReaderboardText(text, maxLines: m.wide ? 3 : 4),
                ),
              if (backTitle.isNotEmpty) _TileTitle(backTitle),
            ],
          ),
      ],
    );
  }
}

class _TemplateCycle extends LiveTile {
  const _TemplateCycle({
    super.key,
    required this.images,
    this.smallBackgroundImage,
    super.title,
    this.count = 0,
    super.backgroundColor,
    super.enableLiveTile,
  }) : super._();
  final List<ImageProvider> images;
  final ImageProvider? smallBackgroundImage;
  final int count;
  @override
  Widget content(BuildContext context, StartTileMetrics m) {
    assert(images.length <= 9);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (m.small && (smallBackgroundImage != null || images.isNotEmpty))
          Image(image: smallBackgroundImage ?? images.first, fit: BoxFit.cover)
        else if (!m.small && images.isNotEmpty)
          _CyclePictures(
            images: images.take(9).toList(),
            enabled: enableLiveTile,
          ),
        if (!m.small && title.isNotEmpty) _TileTitle(title),
        if (count > 0) NotificationIndicator(count: count),
      ],
    );
  }
}

class _CyclePictures extends StatefulWidget {
  const _CyclePictures({required this.images, required this.enabled});
  final List<ImageProvider> images;
  final bool enabled;
  @override
  State<_CyclePictures> createState() => _CyclePicturesState();
}

class _CyclePicturesState extends State<_CyclePictures>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 12500),
  )..addStatusListener(_finish);
  Timer? _wait;
  int _index = 0;
  bool _active = false;
  void _finish(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    setState(() => _index = (_index + 1) % widget.images.length);
    _clock.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_CyclePictures oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed = !listEquals(widget.images, oldWidget.images);
    if (changed) _index = 0;
    _sync(changed: changed);
  }

  void _sync({bool changed = false}) {
    final active =
        widget.enabled &&
        widget.images.length > 1 &&
        TickerMode.valuesOf(context).enabled &&
        (_LiveTileFaceVisibility.of(context)?.active ?? true);
    if (_active == active && !changed) return;
    _active = active;
    _wait?.cancel();
    _clock.reset();
    if (active) {
      _wait = Timer(
        Duration(milliseconds: changed ? 100 : 2500),
        () => _clock.forward(),
      );
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = StartTileMetrics.of(context);
    final height = (m.height * 1.5).round();
    final top = height ~/ -20;
    final pan = m.height - height - 2 * top;
    return AnimatedBuilder(
      animation: _clock,
      builder: (context, _) {
        final ms = _clock.value * 12500;
        final y = ms < 7000
            ? pan * const UixSCurve(10).transform(ms / 7000)
            : ms <= 12000
            ? pan
            : pan +
                  (-height - pan) *
                      const UixLog(100).transform((ms - 12000) / 500);
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            for (var i = 0; i < math.min(2, widget.images.length); i++)
              Positioned(
                top: (top + y + i * height) * uixScale,
                left: 0,
                right: 0,
                height: height * uixScale,
                child: Image(
                  image: widget.images[(_index + i) % widget.images.length],
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              ),
          ],
        );
      },
    );
  }
}
