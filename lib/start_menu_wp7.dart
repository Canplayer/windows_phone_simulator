part of 'start_menu.dart';

/// StartMenu 1169 uses an ordered wrapping repeater and a separate TokenPopup.
/// It does not use the WP8 GridModel or its resize/rearrange adorners.
class _Wp7StartScreen extends StatefulWidget {
  const _Wp7StartScreen({
    super.key,
    required this.initialTiles,
    required this.restoredIds,
    required this.onChanged,
    this.cameraViewport,
    this.onLaunchApp,
    this.onNavigationHint,
    this.onEditModeChanged,
  });
  final List<TileModel> initialTiles;
  final Set<String> restoredIds;
  final ValueChanged<List<TileModel>> onChanged;
  final GlobalKey? cameraViewport;
  final ValueChanged<TileModel>? onLaunchApp;
  final VoidCallback? onNavigationHint;
  final ValueChanged<bool>? onEditModeChanged;

  @override
  State<_Wp7StartScreen> createState() => _Wp7StartScreenState();
}

class _Wp7StartScreenState extends State<_Wp7StartScreen>
    with TickerProviderStateMixin {
  final _viewport = GlobalKey();
  final _scroll = ScrollController();
  final _faces = <String, GlobalKey>{};
  final _contentKeys = <String, GlobalKey>{};
  late List<TileModel> _tiles;
  late final _zoom = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
    reverseDuration: const Duration(milliseconds: 200),
  );
  late final _remove = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  late final _motion = AnimationController(vsync: this);
  StartTileTransition? _transition;
  final _delays = <String, double>{};
  double _zoomFrom = 0, _zoomTo = 0;
  double get _zoomAmount =>
      _zoomFrom +
      (_zoomTo - _zoomFrom) * const UixLog(10).transform(_zoom.value);
  void _animateZoom(bool editing) {
    _zoomFrom = _zoomAmount;
    _zoomTo = editing ? 1 : 0;
    _zoom.duration = Duration(milliseconds: editing ? 400 : 200);
    _zoom.forward(from: 0);
  }

  bool _editing = false;
  bool _dragging = false;
  bool _removing = false;
  String? _focus;
  Rect? _popup;
  Offset? _dragAnchor;
  Timer? _handoff;
  Timer? _edgeTimer;
  int _direction = 0;
  _Wp7Drop? _drop;
  final _rows = <_Wp7Row>[];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_refreshTarget);
    _zoom.addListener(_refreshTarget);
    final restored = <int, _Wp7Row>{};
    for (final original in widget.initialTiles) {
      final t = original.clone();
      if (t.currentSize == TileSize.small) t.currentSize = TileSize.medium;
      if (widget.restoredIds.contains(t.instanceId)) {
        final row = restored.putIfAbsent(t.gridY, () {
          final row = _Wp7Row(null);
          _rows.add(row);
          return row;
        });
        if (t.gridX == 0) {
          row.left = t;
        } else {
          row.right = t;
        }
      } else {
        _append(t);
      }
    }
    _layout();
  }

  void _append(TileModel t) {
    final last = _rows.lastOrNull;
    if (last != null &&
        !last.wide &&
        last.right == null &&
        t.currentSize != TileSize.wide) {
      last.right = t;
    } else {
      _rows.add(_Wp7Row(t));
    }
  }

  void _layout() {
    _rows.removeWhere((r) => r.empty);
    _tiles = [];
    for (final (index, row) in _rows.indexed) {
      for (final tile in [row.left, row.right].nonNulls) {
        tile.gridX = tile == row.left ? 0 : 2;
        tile.gridY = index * 2;
        _tiles.add(tile);
      }
    }
    widget.onChanged(_tiles);
  }

  void pinApp(App app) {
    if (_tiles.any((t) => t.app.id == app.id)) return;
    setState(() {
      _append(
        TileModel(
          instanceId: app.id,
          app: app,
          currentSize: TileSize.medium,
          gridX: 0,
          gridY: 0,
        ),
      );
      _layout();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: const UixEaseIn(10, .5),
        );
      }
    });
  }

  Rect? _faceRect(TileModel tile) {
    final face = _faces[tile.instanceId]?.currentContext?.findRenderObject();
    final viewport = _viewport.currentContext?.findRenderObject();
    if (face is! RenderBox || viewport is! RenderBox) return null;
    return Rect.fromPoints(
      viewport.globalToLocal(face.localToGlobal(Offset.zero)),
      viewport.globalToLocal(
        face.localToGlobal(Offset(face.size.width, face.size.height)),
      ),
    );
  }

  Rect? _popupRect(TileModel tile) {
    final rect = _faceRect(tile);
    if (rect == null) return null;
    return Rect.fromCenter(
      center: rect.center,
      width: (tile.currentSize == TileSize.wide ? 358 : 173) * uixScale,
      height: 173 * uixScale,
    );
  }

  void _select(TileModel tile) {
    if (_removing) return;
    final rect = _popupRect(tile);
    if (rect == null) return;
    _handoff?.cancel();
    final entering = !_editing;
    setState(() {
      _focus = tile.instanceId;
      final delta = _revealFocus(tile);
      _popup = rect.shift(Offset(0, -delta * .8));
      _editing = true;
    });
    if (entering) {
      _animateZoom(true);
      widget.onEditModeChanged?.call(true);
    }
  }

  void exitEditMode() {
    if (!_editing || _removing) return;
    _stopDrag();
    setState(() {
      _editing = false;
      if (_focus != null) {
        final tile = _tiles.firstWhere((t) => t.instanceId == _focus);
        _popup = Rect.fromLTWH(
          (28 + tile.gridX * 92.5) * uixScale,
          (93 + tile.gridY * 92.5) * uixScale - _scroll.offset,
          _popup!.width,
          _popup!.height,
        );
        // TokenPopupHide / TokenReplaceWithPopup exchange alpha at 200..201 ms.
        _handoff = Timer(const Duration(milliseconds: 201), () {
          setState(() {
            _focus = null;
            _popup = null;
          });
        });
      }
    });
    _animateZoom(false);
    widget.onEditModeChanged?.call(false);
  }

  void _beginDrag(TileModel tile, Offset global) {
    if (_removing || _dragging) return;
    if (!_editing || _focus != tile.instanceId) _select(tile);
    final box = _viewport.currentContext?.findRenderObject();
    if (box is! RenderBox || _popup == null) return;
    _dragAnchor = box.globalToLocal(global) - _popup!.topLeft;

    // Holding establishes focus; motion starts only after the pointer moves.
    _dragging = false;
  }

  void _moveDrag(Offset global) {
    final box = _viewport.currentContext?.findRenderObject();
    if (box is! RenderBox || _dragAnchor == null || _popup == null) {
      return;
    }
    final point = box.globalToLocal(global);

    if (!_dragging &&
        (point - _dragAnchor! - _popup!.topLeft).distance < 4 * uixScale) {
      return;
    }
    setState(() {
      _dragging = true;
      _popup = (point - _dragAnchor!) & _popup!.size;
    });
    _refreshTarget();
    final dir = point.dy < box.size.height * .2
        ? -1
        : point.dy > box.size.height * .8
        ? 1
        : 0;
    if (dir != _direction) {
      _direction = dir;
      _edgeTimer?.cancel();
      if (dir != 0) {
        _edgeTimer = Timer(const Duration(milliseconds: 500), _scrollAt);
      }
    }
  }

  void _refreshTarget() {
    if (!_dragging || !_scroll.hasClients || _popup == null) return;
    final box = _viewport.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final center = box.size.center(Offset.zero);
    final local =
        (_popup!.center - center) / (1 - .2 * _zoomAmount) +
        center +
        Offset(0, _scroll.offset);
    final active = _tiles.firstWhere((t) => t.instanceId == _focus);
    final drop = _Wp7Drop.probe(
      _rows,
      active,
      local / uixScale - const Offset(28, 93),
    );
    if (_drop?.row != drop?.row ||
        _drop?.left != drop?.left ||
        _drop?.edge != drop?.edge ||
        _drop?.force != drop?.force) {
      setState(() => _drop = drop);
    }
  }

  void _scrollAt() {
    if (!mounted || !_dragging || !_scroll.hasClients || _direction == 0) {
      return;
    }
    final position = _scroll.position;
    final target = (position.pixels + _direction * 358 * uixScale).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target == position.pixels) return;
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 300),
      curve: const UixEaseIn(10, .5),
    );
    _edgeTimer = Timer(const Duration(milliseconds: 350), _scrollAt);
  }

  void _stopDrag() {
    _edgeTimer?.cancel();
    _direction = 0;
    _dragAnchor = null;
    _drop = null;
    _dragging = false;
  }

  // Token.a24: keep the focused row visible when dragging stops.
  // Styles.FocusScrollPosition is unlocked, with 12/20 UIX padding.
  double _revealFocus(TileModel tile) {
    final height = _scroll.position.viewportDimension;
    final top = (93 + tile.gridY * 92.5) * uixScale;
    final maxScroll = math.max(
      0.0,
      (186 + 185 * _rows.length) * uixScale - height,
    );
    final start = top - 12 * uixScale;
    final end = top + (173 + 20) * uixScale - height;
    final target = math
        .min(start, math.max(end, _scroll.offset))
        .clamp(0.0, maxScroll);
    final delta = target - _scroll.offset;
    if (delta != 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !_editing ||
            _dragging ||
            _focus != tile.instanceId ||
            !_scroll.hasClients) {
          return;
        }
        _scroll.animateTo(
          target,
          duration: const Duration(milliseconds: 300),
          curve: const UixEaseIn(10, .5),
        );
      });
    }
    return delta;
  }

  void _endDrag({bool cancel = false}) {
    if (!_dragging) {
      _dragAnchor = null;
      return;
    }
    final box = _viewport.currentContext!.findRenderObject()! as RenderBox;
    final tile = _tiles.firstWhere((t) => t.instanceId == _focus);
    final drop = _drop;
    if (_scroll.position.isScrollingNotifier.value) {
      _scroll.jumpTo(_scroll.offset);
    }
    setState(() {
      _stopDrag();
      if (!cancel && drop != null) {
        drop.commit(_rows, tile);
        _layout();
      }
      // Slot widgets may still be animating from the previous layout.
      final center = box.size.center(Offset.zero);
      final offset = _scroll.offset + _revealFocus(tile);
      final destination = Offset(
        (28 + 92.5 * tile.gridX) * uixScale + _popup!.width / 2,
        (93 + 92.5 * tile.gridY) * uixScale + _popup!.height / 2 - offset,
      );
      _popup = Rect.fromCenter(
        center: center + (destination - center) * .8,
        width: _popup!.width,
        height: _popup!.height,
      );
    });
  }

  Future<void> _unpin() async {
    if (_removing) return;
    setState(() => _removing = true);
    try {
      await _remove.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    setState(() {
      final tile = _tiles.firstWhere((t) => t.instanceId == _focus);
      _rows.firstWhere((r) => r.contains(tile)).remove(tile);
      _focus = null;
      _popup = null;
      _removing = false;
      _layout();
    });
    if (_tiles.isEmpty) exitEditMode();
  }

  Future<void> playTransition(
    StartTileTransition transition, {
    String? clickedId,
  }) async {
    if (!_scroll.hasClients) return;
    final viewport = _scroll.position.viewportDimension;
    _delays.clear();
    for (final tile in _tiles) {
      final top = 93 * uixScale + tile.gridY * 92.5 * uixScale - _scroll.offset;
      if (tile.instanceId != clickedId &&
          (top >= viewport || top + 173 * uixScale <= 0)) {
        continue;
      }
      _delays[tile.instanceId] = transition.delayFor(
        column: tile.gridX,
        columns: 4,
        topInViewport: top,
        viewportHeight: viewport,
        cellSize: 80.5 * uixScale,
        cellSpacing: 12 * uixScale,
        clicked: tile.instanceId == clickedId,
      );
    }
    if (_delays.isEmpty) return;
    setState(() {
      _transition = transition;
      _motion.duration = Duration(
        microseconds:
            ((_delays.values.reduce(math.max) + transition.durationMs) * 1000)
                .round(),
      );
    });
    try {
      await _motion.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    }
  }

  Widget _face(TileModel tile, {bool popup = false}) {
    // Native leaves the original view transparent. Flutter moves the content
    // subtree into its popup to retain State and avoid duplicate GlobalKeys;
    // the invisible source slot still supplies the original layout geometry.
    Widget content() => KeyedSubtree(
      key: _contentKeys.putIfAbsent(tile.instanceId, GlobalKey.new),
      child: tile.app.buildTile(tile.currentSize, 4),
    );
    if (popup) return content();
    return SizedBox.expand(
      key: _faces.putIfAbsent(tile.instanceId, GlobalKey.new),
      child: _focus == tile.instanceId
          ? SizedBox.expand(key: ValueKey('wp7-placeholder-${tile.instanceId}'))
          : content(),
    );
  }

  Widget _animatedFace(TileModel tile) {
    final face = Tile(
      onTap: _editing ? null : () => widget.onLaunchApp?.call(tile),
      child: _face(tile),
    );
    final transition = _transition;
    if (transition == null) return face;
    return StartTransitionTransform(
      clock: _motion,
      transition: transition,
      delay: _delays[tile.instanceId] ?? 0,
      cameraViewport: widget.cameraViewport ?? _viewport,
      child: face,
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final bottom = _tiles.fold(0, (value, t) => math.max(value, t.gridY + 2));
      final focused = _tiles.where((t) => t.instanceId == _focus).firstOrNull;
      return NotificationListener<ScrollEndNotification>(
        onNotification: (n) {
          if (!_editing &&
              n.metrics.maxScrollExtent > 0 &&
              n.metrics.extentAfter == 0) {
            widget.onNavigationHint?.call();
          }
          return false;
        },
        child: Listener(
          onPointerCancel: (_) => _endDrag(cancel: true),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _editing ? exitEditMode : null,
            child: Stack(
              key: _viewport,
              clipBehavior: Clip.none,
              children: [
                AnimatedBuilder(
                  animation: _zoom,
                  builder: (context, child) {
                    final p = _zoomAmount;
                    return Opacity(
                      opacity: 1 - .3 * p,
                      child: Transform.scale(
                        scale: 1 - .2 * p,
                        alignment: Alignment.center,
                        child: child,
                      ),
                    );
                  },
                  child: NotificationListener<UserScrollNotification>(
                    onNotification: (n) {
                      if (_editing &&
                          n.direction != ScrollDirection.idle &&
                          !_dragging &&
                          _focus != null) {
                        setState(() {
                          _focus = null;
                          _popup = null;
                        });
                      }
                      return false;
                    },
                    child: SingleChildScrollView(
                      controller: _scroll,
                      clipBehavior: Clip.none,
                      child: SizedBox(
                        width: constraints.maxWidth,
                        height:
                            93 * uixScale +
                            bottom * 92.5 * uixScale +
                            93 * uixScale,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            for (final tile in _tiles)
                              AnimatedPositioned(
                                key: ValueKey('wp7-slot-${tile.instanceId}'),
                                duration: const Duration(milliseconds: 200),
                                curve: const UixEaseIn(10, .5),
                                left:
                                    28 * uixScale +
                                    tile.gridX * 92.5 * uixScale,
                                top:
                                    93 * uixScale +
                                    tile.gridY * 92.5 * uixScale,
                                width:
                                    (tile.currentSize == TileSize.wide
                                        ? 358
                                        : 173) *
                                    uixScale,
                                height: 173 * uixScale,
                                child: GestureDetector(
                                  onTap: _editing ? () => _select(tile) : null,
                                  child: RawGestureDetector(
                                    gestures: {
                                      _Wp7Hold:
                                          GestureRecognizerFactoryWithHandlers<
                                            _Wp7Hold
                                          >(_Wp7Hold.new, (r) {
                                            r.editing = _editing;
                                            r.onLongPressStart = (d) =>
                                                _beginDrag(
                                                  tile,
                                                  d.globalPosition,
                                                );
                                            r.onLongPressMoveUpdate = (d) =>
                                                _moveDrag(d.globalPosition);
                                            r.onLongPressEnd = (_) =>
                                                _endDrag();
                                          }),
                                    },
                                    behavior: HitTestBehavior.opaque,
                                    child: _Wp7DropHint(
                                      tile.instanceId,
                                      focused == null
                                          ? _still
                                          : _drop?.hint(tile, focused) ??
                                                _still,
                                      Opacity(
                                        opacity: _focus == tile.instanceId
                                            ? 0
                                            : 1,
                                        child: _RearrangeIdle(
                                          isFloating: _editing,
                                          child: Transform.scale(
                                            scale: _editing ? .95 : 1,
                                            child: _animatedFace(tile),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (focused != null && _popup != null)
                  AnimatedPositioned(
                    key: ValueKey("wp7-popup-${focused.instanceId}"),
                    duration: _dragging
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    curve: const UixEaseIn(10, .5),
                    left: _popup!.left - 24 * uixScale,
                    top: _popup!.top - 24 * uixScale,
                    width: _popup!.width + 48 * uixScale,
                    height: _popup!.height + 48 * uixScale,
                    child: IgnorePointer(
                      ignoring: !_editing,
                      child: GestureDetector(
                        dragStartBehavior: DragStartBehavior.down,
                        onTap: exitEditMode,
                        onPanStart: (d) =>
                            _beginDrag(focused, d.globalPosition),
                        onPanUpdate: (d) => _moveDrag(d.globalPosition),
                        onPanEnd: (_) => _endDrag(),
                        onPanCancel: () => _endDrag(cancel: true),
                        child: AnimatedBuilder(
                          animation: _remove,
                          builder: (context, child) {
                            final ms = _remove.value * 300;
                            final scale =
                                1 -
                                .5 *
                                    const UixLog(10)
                                        .transform((ms / 200).clamp(0.0, 1.0));
                            final alpha = _removing
                                ? 1 - const UixLog(10).transform(_remove.value)
                                : _dragging
                                ? .85
                                : 1.0;
                            return Opacity(
                              opacity: alpha,
                              child: Transform.scale(
                                scale: _removing ? scale : 1,
                                child: child,
                              ),
                            );
                          },
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(
                                child: Padding(
                                  padding: const EdgeInsets.all(24 * uixScale),
                                  child: _face(focused, popup: true),
                                ),
                              ),
                              if (_editing && !_dragging && !_removing)
                                Positioned(
                                  top: 0,
                                  right: 0,
                                  child: _Wp7ImageButton(
                                    label: 'Unpin',
                                    asset: 'unpin',
                                    padding: const EdgeInsets.all(
                                      12 * uixScale,
                                    ),
                                    onPressed: _unpin,
                                  ),
                                ),
                            ],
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
    },
  );

  @override
  void dispose() {
    _stopDrag();
    _handoff?.cancel();
    _zoom.dispose();
    _remove.dispose();
    _motion.dispose();
    _scroll.dispose();
    super.dispose();
  }
}

class _Wp7ImageButton extends StatefulWidget {
  const _Wp7ImageButton({
    required this.label,
    required this.asset,
    required this.onPressed,
    this.padding = EdgeInsets.zero,
  });
  final String label, asset;
  final VoidCallback? onPressed;
  final EdgeInsets padding;
  @override
  State<_Wp7ImageButton> createState() => _Wp7ImageButtonState();
}

class _Wp7ImageButtonState extends State<_Wp7ImageButton> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: widget.label,
    button: true,
    onTap: widget.onPressed,
    excludeSemantics: true,
    child: Tile(
      onTap: widget.onPressed,
      onTouch: (down) => setState(() => _down = down),
      child: Padding(
        padding: widget.padding,
        child: Image.asset(
          'images/wp7_start/${widget.asset}${_down && widget.asset == 'unpin' ? '_down' : ''}.png',
          width: 43 * uixScale,
          height: 43 * uixScale,
          color: widget.asset == 'arrow' || !_down
              ? Theme.of(context).colorScheme.onSurface
              : null,
        ),
      ),
    ),
  );
}

class _Wp7Hold extends LongPressGestureRecognizer {
  bool editing = false;
  @override
  Duration? get deadline =>
      editing ? const Duration(milliseconds: 200) : super.deadline;
}
