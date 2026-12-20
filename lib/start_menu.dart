import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart'
    show LongPressGestureRecognizer, DragStartBehavior;
import 'package:flutter/rendering.dart';
import 'package:metro_ui/animations.dart';
import 'package:metro_ui/metro_theme_extensions.dart';
import 'package:metro_ui/uix_metrics.dart';
import 'package:metro_ui/uix_typography.dart';
import 'package:metro_ui/widgets/tile.dart';
import 'package:windows_phone_simulator/global_perspective.dart';
import 'package:metro_ui/widgets/uix_text.dart';

import 'start_menu_motion.dart';

part 'live_tile.dart';
part 'tile_indicator.dart';
part 'tile_faces.dart';
part 'live_tile_templates.dart';
part 'start_menu_grid.dart';
part 'start_menu_wp7.dart';
part 'wp7_reorder.dart';

const startAssets = 'images/wp8_start';
const _gridCell = 99 * uixScale;
const _gridGap = 12 * uixScale;
const _gridTop = 95 * uixScale;
const _adornerExtent = 45 * uixScale;
const _gridScaleInEdit = .9;
const _rearrangeCurve = UixLog(150);
const _rearrangeDuration = Duration(milliseconds: 200);

//磁贴大小枚举
enum TileSize {
  small, // 1x1 小
  medium, // 2x2 中
  wide, // 4x2 宽
}

//应用数据模型
class App {
  final String id; // 应用包名/唯一标识，如 'com.example.weather'
  final String name; // 应用名称，如 '天气'
  final Widget icon; // 用于应用列表(App List)的图标
  final Widget page; // 点击磁贴后跳转的页面组件

  final Widget tile;
  final bool supportsWide;

  final Color? themeColor; // 应用主题色 (用于磁贴背景底色等)

  App({
    required this.id,
    required this.name,
    required this.icon,
    required this.page,
    required this.tile,
    this.supportsWide = false,
    this.themeColor,
  });

  Widget buildTile(TileSize size, int columns) => _TileScope(
    size: size,
    columns: columns,
    background: themeColor,
    child: tile,
  );
}

//磁贴实例
class TileModel {
  final String instanceId; // 磁贴的实例ID (因为桌面上可能允许放两个相同的应用快捷方式)
  final App app; // 🌟 核心：它指向哪个应用

  TileSize currentSize; // 🌟 当前在桌面上展示的尺寸

  int gridX;
  int gridY;

  Offset? dragPixelOffset;
  GlobalKey key;

  TileModel({
    required this.instanceId,
    required this.app,
    required this.currentSize,
    required this.gridX,
    required this.gridY,
  }) : key = GlobalKey();

  TileModel clone() {
    return TileModel(
      instanceId: instanceId,
      app: app,
      currentSize: currentSize,
      gridX: gridX,
      gridY: gridY,
    )..key = key;
  }

  // --- 动态计算占用网格数 ---
  int get widthCells {
    switch (currentSize) {
      case TileSize.small:
        return 1;
      case TileSize.medium:
        return 2;
      case TileSize.wide:
        return 4;
    }
  }

  int get heightCells {
    switch (currentSize) {
      case TileSize.small:
        return 1;
      case TileSize.medium:
        return 2;
      case TileSize.wide:
        return 2;
    }
  }
}

class StartMenu extends StatefulWidget {
  final List<TileModel> initialTiles;

  /// Number of small cells across. A wide tile spans four cells.
  final int columns;
  final GlobalKey? cameraViewport;
  final VoidCallback? onOpenApps;
  final VoidCallback? onNavigationHint;
  final ValueChanged<TileModel>? onLaunchApp;
  final ValueChanged<bool>? onEditModeChanged;

  const StartMenu({
    super.key,
    required this.initialTiles,
    this.columns = 4,
    this.cameraViewport,
    this.onOpenApps,
    this.onNavigationHint,
    this.onLaunchApp,
    this.onEditModeChanged,
  }) : assert(columns >= 4);

  @override
  StartMenuState createState() => StartMenuState();
}

enum _DragInput { hold, vertical, horizontal }

class StartMenuState extends State<StartMenu>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin<StartMenu> {
  @override
  bool get wantKeepAlive => true;

  late List<TileModel> tiles;
  final ScrollController _scrollController = ScrollController();
  late final AnimationController _transitionController;
  StartTileTransition? _transition;
  Map<String, double> _transitionDelays = {};

  final _wp7Key = GlobalKey<_Wp7StartScreenState>();
  List<TileModel>? _wp7Tiles;
  bool get _isWp7 =>
      MetroSystemThemeData.of(context).version == MetroDesignVersion.wp7;
  double get _topMargin =>
      MetroSystemThemeData.of(context).version == MetroDesignVersion.wp81
      ? 56 * uixScale
      : _gridTop;
  int get _columns => math.max(4, widget.columns);

  void _syncWp7Layout(List<TileModel> value) {
    _wp7Tiles = value;
    final ids = value.map((t) => t.instanceId).toSet();
    tiles.removeWhere((t) => !ids.contains(t.instanceId));
    for (final tile in value) {
      if (tiles.any((t) => t.instanceId == tile.instanceId)) continue;
      final added = tile.clone();
      final spot = _findEmptySpot(tiles, added.widthCells, added.heightCells);
      added.gridX = spot.dx.toInt();
      added.gridY = spot.dy.toInt();
      tiles.add(added);
    }
  }

  Future<void> startPushNextAnimations(String tileId) =>
      _playTransition(StartTileTransition.forwardOut, clickedId: tileId);

  Future<void> startPopNextAnimations() =>
      _playTransition(StartTileTransition.backwardIn);

  Future<void> startPushAnimations() =>
      _playTransition(StartTileTransition.forwardIn);

  Future<void> _playTransition(
    StartTileTransition transition, {
    String? clickedId,
  }) async {
    if (_isWp7) {
      await _wp7Key.currentState?.playTransition(
        transition,
        clickedId: clickedId,
      );
      return;
    }
    final box = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !_scrollController.hasClients) return;
    final version = MetroSystemThemeData.of(context).version;
    transition = transition.forVersion(version);
    final hintEnd =
        widget.onOpenApps != null && version != MetroDesignVersion.wp7
        ? transition.appListHintDurationMs
        : 0;
    final scroll = _scrollController.position;
    final viewport = scroll.viewportDimension;
    final geometry = StartGridGeometry.forViewport(
      _columns,
      box.size.width - 2 * _adornerExtent,
    );
    if (geometry.cellSize <= 0) return;
    final pitch = geometry.pitch;
    final delays = <String, double>{};
    for (final tile in tiles) {
      final top = _topMargin + tile.gridY * pitch - scroll.pixels;
      final bottom = top + tile.heightCells * pitch - geometry.spacing;
      if (tile.instanceId != clickedId && (bottom <= 0 || top >= viewport)) {
        continue;
      }
      delays[tile.instanceId] = transition.delayFor(
        column: tile.gridX,
        columns: _columns,
        topInViewport: top,
        viewportHeight: viewport,
        cellSize: geometry.cellSize,
        cellSpacing: geometry.spacing,
        clicked: tile.instanceId == clickedId,
      );
    }
    final tilesEnd = delays.isEmpty
        ? 0.0
        : delays.values.reduce(math.max) + transition.durationMs;
    final endMs = math.max(tilesEnd, hintEnd);
    if (endMs == 0) return;
    setState(() {
      _transition = transition;
      _transitionDelays = delays;
      _transitionController.duration = Duration(
        microseconds: (endMs * 1000).round(),
      );
    });
    try {
      await _transitionController.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    }
  }

  final GlobalKey _stackKey = GlobalKey();
  final GlobalKey _scrollViewportKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _transitionController = AnimationController(vsync: this);
    _scrollController.addListener(_followHoverScroll);
    tiles = widget.initialTiles.map((tile) => tile.clone()).toList();
    _reflowColumns();
  }

  @override
  void didUpdateWidget(covariant StartMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.columns == widget.columns) return;
    if (draggingTileId != null) _abandonDrag();
    _transitionController.stop();
    _transition = null;
    _reflowColumns();
  }

  void _reflowColumns() {
    final retained = <TileModel>[];
    final displaced = <TileModel>[];
    for (final tile in tiles) {
      if (tile.gridX >= 0 && tile.gridX + tile.widthCells <= _columns) {
        retained.add(tile);
      } else {
        displaced.add(tile);
      }
    }
    for (final tile in displaced) {
      final position = _findEmptySpot(
        retained,
        tile.widthCells,
        tile.heightCells,
      );
      tile.gridX = position.dx.toInt();
      tile.gridY = position.dy.toInt();
      retained.add(tile);
    }
  }

  /// 自动寻找能够容纳指定宽高的空余网格坐标
  /// 逻辑：从“试图与最底部边缘平齐”的 Y 坐标开始尝试。
  /// 如果该行没有任何一列能放下，则一行一行（y++）向下移动，直到找到空位。
  Offset _findEmptySpot(List<TileModel> currentTiles, int width, int height) {
    int maxGridY = 0;
    for (var tile in currentTiles) {
      if (tile.gridY + tile.heightCells > maxGridY) {
        maxGridY = tile.gridY + tile.heightCells;
      }
    }

    int y = math.max(0, maxGridY - height);

    while (true) {
      for (int x = 0; x <= _columns - width; x++) {
        bool isOverlapping = false;
        for (var tile in currentTiles) {
          if (x < tile.gridX + tile.widthCells &&
              x + width > tile.gridX &&
              y < tile.gridY + tile.heightCells &&
              y + height > tile.gridY) {
            isOverlapping = true;
            break;
          }
        }
        if (!isOverlapping) {
          return Offset(x.toDouble(), y.toDouble());
        }
      }
      y++;
    }
  }

  // 3. 🌟 新增对外的公共方法，供 LauncherPage 调用
  bool isPinned(App app) => tiles.any((tile) => tile.app.id == app.id);

  void pinApp(App app) {
    if (_isWp7) {
      _wp7Key.currentState?.pinApp(app);
      return;
    }
    if (isPinned(app)) return;
    int newWidthCells = 2; // 默认中磁贴
    int newHeightCells = 2;

    Offset emptySpot = _findEmptySpot(tiles, newWidthCells, newHeightCells);

    setState(() {
      tiles.add(
        TileModel(
          instanceId: app.id,
          app: app,
          currentSize: TileSize.medium,
          gridX: emptySpot.dx.toInt(),
          gridY: emptySpot.dy.toInt(),
        ),
      );
    });

    _ensureTileVisible(tiles.last);
  }

  @override
  void dispose() {
    hoverTimer?.cancel();
    _edgeTimer?.cancel();
    _scrollController.dispose();
    _transitionController.dispose();
    super.dispose();
  }

  bool isEditMode = false;
  String? selectedTileId;
  String? draggingTileId;
  Offset? initialDragOffset;
  Offset? initialTouchPosition;
  bool hasMetDragThreshold = false;
  _DragInput? _dragInput;
  int? _editPointer;
  String? _removingTileId;
  Timer? _edgeTimer;
  bool _hoverScrolling = false;
  bool _followScheduled = false;
  Offset? _dragGlobal;
  Offset? _lastPreviewPointer;
  double? _dragPitch;

  // --- 引擎状态 ---
  List<TileModel>? originalItems;
  Timer? hoverTimer;
  int lastHoverX = -1;
  int lastHoverY = -1;

  void exitEditMode() {
    if (_isWp7) {
      _wp7Key.currentState?.exitEditMode();
      return;
    }
    if (isEditMode && _removingTileId == null) {
      setState(() {
        if (draggingTileId != null) _abandonDrag();
        isEditMode = false;
        selectedTileId = null;
      });
      if (widget.onEditModeChanged != null) {
        widget.onEditModeChanged!(false);
      }
    }
  }

  void _finishUnpin(String id) {
    if (_removingTileId != id) return;
    setState(() {
      _removingTileId = null;
      tiles.removeWhere((tile) => tile.instanceId == id);
      selectedTileId = null;
      if (tiles.isNotEmpty) _finalizeLayout();
    });
    if (tiles.isEmpty) exitEditMode();
  }

  void _ensureTileVisible(TileModel requested) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _stackKey.currentContext?.findRenderObject() as RenderBox?;
      if (!mounted || box == null || !_scrollController.hasClients) return;
      final index = tiles.indexWhere(
        (tile) => tile.instanceId == requested.instanceId,
      );
      if (index < 0) return;
      final tile = tiles[index];
      final geometry = StartGridGeometry.forViewport(
        _columns,
        box.size.width - 2 * _adornerExtent,
      );
      final pitch = geometry.pitch;
      final position = _scrollController.position;
      final controls = selectedTileId == tile.instanceId ? 45 * uixScale : 0.0;
      final top = _topMargin + tile.gridY * pitch - controls;
      final bottom =
          top + tile.heightCells * pitch - geometry.spacing + 2 * controls;
      final offset = position.pixels;
      final viewport = position.viewportDimension;
      final target = top < offset
          ? top
          : bottom > offset + viewport
          ? bottom - viewport
          : offset;
      final clamped = target.clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if (clamped != offset) {
        _scrollController.animateTo(
          clamped,
          duration: const Duration(milliseconds: 350),
          curve: const UixLog(150),
        );
      }
    });
  }

  List<TileModel>? _computePreview(int targetX, int targetY) {
    final committed = originalItems;
    final dragged = _draggedTile;
    if (committed == null || dragged == null) return null;

    final preview = committed.map((tile) => tile.clone()).toList();
    final active = preview.firstWhere(
      (tile) => tile.instanceId == dragged.instanceId,
    );
    _GridDisplacement(
      preview,
      active,
      _columns,
    ).place(_GridRect(targetX, targetY, active.widthCells, active.heightCells));
    active.dragPixelOffset = dragged.dragPixelOffset;
    return preview;
  }

  /// 碰撞推挤并刷新 UI（包含 setState）
  void _updatePreview(int targetX, int targetY) {
    final nextLayout = _computePreview(targetX, targetY);
    if (nextLayout != null) {
      setState(() {
        tiles = nextLayout;
      });
    }
  }

  /// 整理布局（纯计算，不调 setState）
  ///
  /// 注意：此方法假设 [tiles] 非空，调用前请自行判空。
  void _finalizeLayout() {
    // 只做计算，不套 setState —— 由外层业务方统一调用 setState
    final minY = tiles.map((e) => e.gridY).reduce((a, b) => a < b ? a : b);
    if (minY < 0) {
      final offset = minY.abs();
      for (final item in tiles) {
        item.gridY += offset;
      }
    }
    _compactLayout(tiles);
  }

  void _compactLayout(List<TileModel> allItems) {
    int maxY = allItems.fold(
      0,
      (max, e) => e.gridY + e.heightCells > max ? e.gridY + e.heightCells : max,
    );
    for (int y = 0; y < maxY; y++) {
      bool isRowOccupied = allItems.any(
        (item) => y >= item.gridY && y < item.gridY + item.heightCells,
      );
      if (!isRowOccupied) {
        bool hasItemsBelow = allItems.any((item) => item.gridY > y);
        if (hasItemsBelow) {
          for (var item in allItems) {
            if (item.gridY > y) item.gridY -= 1;
          }
          y--;
          maxY--;
        }
      }
    }
  }

  // --- 滑动核心接管 ---
  void _onDragStart(
    TileModel tile,
    Offset touchPosition,
    double left,
    double top,
    _DragInput input,
  ) {
    if (_removingTileId != null) return;
    setState(() {
      _dragInput = input;
      if (!isEditMode) {
        if (widget.onEditModeChanged != null) {
          widget.onEditModeChanged!(true);
        }
      }
      isEditMode = true;

      selectedTileId = tile.instanceId;
      draggingTileId = tile.instanceId;
      initialDragOffset = Offset(left, top);
      initialTouchPosition = touchPosition;
      hasMetDragThreshold = false;
      tile.dragPixelOffset = initialDragOffset;

      originalItems = tiles.map((e) => e.clone()).toList();
    });

    // 🌟 长按激活时也保证它在视口内
    _ensureTileVisible(tile);
  }

  int _dropColumn(TileModel tile, double pixels, double pitch) {
    final position = pixels / pitch;
    final left = position.floor();
    final threshold = left % tile.widthCells == 0 ? .7 : .4;
    final column = position - left < threshold ? left : left + 1;
    return column.clamp(0, _columns - tile.widthCells);
  }

  // GridDrop.uix retains the finger-to-face offset and relays a preview
  // only after the normalized pointer has held steady for 120 ms.
  void _onDragUpdate(TileModel tile, Offset global, double pitch) {
    if (draggingTileId != tile.instanceId ||
        initialTouchPosition == null ||
        initialDragOffset == null) {
      return;
    }
    _dragGlobal = global;
    _dragPitch = pitch;
    _refreshDragPosition();
    if (!hasMetDragThreshold) return;

    final viewport =
        _scrollViewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (viewport == null || viewport.size.isEmpty) return;
    final local = viewport.globalToLocal(global);
    final normalized = Offset(
      local.dx / viewport.size.width,
      local.dy / viewport.size.height,
    );
    if (_hoverDirection == 0) {
      _stopHoverScroll();
    } else {
      _edgeTimer ??= Timer(const Duration(milliseconds: 500), _hoverScrollTick);
    }

    final previous = _lastPreviewPointer;
    if (previous == null ||
        (normalized.dx - previous.dx).abs() > .004 ||
        (normalized.dy - previous.dy).abs() > .003) {
      _lastPreviewPointer = normalized;
      _queueDropPreview();
    }
  }

  TileModel? get _draggedTile {
    final index = tiles.indexWhere((tile) => tile.instanceId == draggingTileId);
    return index < 0 ? null : tiles[index];
  }

  void _refreshDragPosition() {
    final global = _dragGlobal;
    final tile = _draggedTile;
    final anchor = initialTouchPosition;
    final origin = initialDragOffset;
    final grid = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (global == null ||
        tile == null ||
        anchor == null ||
        origin == null ||
        grid == null) {
      return;
    }
    final delta = grid.globalToLocal(global) - anchor;
    if (delta == Offset.zero && !hasMetDragThreshold) return;
    setState(() {
      hasMetDragThreshold = true;
      tile.dragPixelOffset = origin + delta;
    });
  }

  void _queueDropPreview() {
    hoverTimer?.cancel();
    if (_hoverScrolling) return;
    hoverTimer = Timer(const Duration(milliseconds: 120), () {
      final tile = _draggedTile;
      final offset = tile?.dragPixelOffset;
      final pitch = _dragPitch;
      if (!mounted || tile == null || offset == null || pitch == null) return;
      final x = _dropColumn(tile, offset.dx, pitch);
      final y = math.max(0, (offset.dy / pitch).round());
      if (x == lastHoverX && y == lastHoverY) return;
      lastHoverX = x;
      lastHoverY = y;
      _updatePreview(x, y);
    });
  }

  // GridScroll.uix: outer 20%, 500 ms dwell, then a 200 ms linear step
  // with a magnitude proportional to depth into the edge zone.
  double get _hoverDirection {
    final global = _dragGlobal;
    final viewport =
        _scrollViewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (global == null || viewport == null || viewport.size.isEmpty) return 0;
    final y = viewport.globalToLocal(global).dy / viewport.size.height;
    if (y < .2) return ((y - .2) / .2).clamp(-1.0, 0.0);
    if (y > .8) return ((y - .8) / .2).clamp(0.0, 1.0);
    return 0;
  }

  void _hoverScrollTick() {
    _edgeTimer = null;
    if (!mounted || !hasMetDragThreshold || !_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    final target = (position.pixels + _hoverDirection * 250 * uixScale).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target == position.pixels) {
      _stopHoverScroll();
      _queueDropPreview();
      return;
    }
    if (!_hoverScrolling) {
      _hoverScrolling = true;
      hoverTimer?.cancel();
      lastHoverX = lastHoverY = -1;
      final previewOffset = _draggedTile?.dragPixelOffset;
      if (originalItems case final committed?) {
        setState(() {
          tiles = committed.map((tile) => tile.clone()).toList();
          _draggedTile?.dragPixelOffset = previewOffset;
        });
      }
    }
    const step = Duration(milliseconds: 200);
    _scrollController.animateTo(target, duration: step, curve: Curves.linear);
    _edgeTimer = Timer(step, _hoverScrollTick);
  }

  void _followHoverScroll() {
    if (!_hoverScrolling || _followScheduled) return;
    _followScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _followScheduled = false;
      if (mounted && _hoverScrolling) _refreshDragPosition();
    });
  }

  void _stopHoverScroll() {
    _edgeTimer?.cancel();
    _edgeTimer = null;
    if (!_hoverScrolling) return;
    _hoverScrolling = false;
    if (_scrollController.hasClients) {
      final position = _scrollController.position;
      position.jumpTo(position.pixels);
    }
    _queueDropPreview();
  }

  void _abandonDrag() {
    hoverTimer?.cancel();
    if (originalItems case final saved?) tiles = saved;
    _clearDrag();
  }

  void _clearDrag() {
    _stopHoverScroll();
    hoverTimer?.cancel();
    _dragGlobal = null;
    _dragPitch = null;
    _lastPreviewPointer = null;
    for (final tile in tiles) {
      tile.dragPixelOffset = null;
    }
    draggingTileId = null;
    _dragInput = null;
    initialDragOffset = null;
    initialTouchPosition = null;
    hasMetDragThreshold = false;
    originalItems = null;
    lastHoverX = -1;
    lastHoverY = -1;
  }

  void _onDragEnd(TileModel tile, double cellSize) {
    setState(() {
      hoverTimer?.cancel();

      if (tile.dragPixelOffset != null && hasMetDragThreshold) {
        final finalX = _dropColumn(tile, tile.dragPixelOffset!.dx, cellSize);
        final finalY = math.max(
          0,
          (tile.dragPixelOffset!.dy / cellSize).round(),
        );
        tiles = _computePreview(finalX, finalY) ?? tiles;
        _finalizeLayout();
      } else {
        if (originalItems != null) {
          tiles = originalItems!;
        }
      }

      _clearDrag();
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_isWp7) {
      return _Wp7StartScreen(
        key: _wp7Key,
        restoredIds: {
          for (final tile in _wp7Tiles ?? <TileModel>[]) tile.instanceId,
        },
        initialTiles: [
          for (final tile in _wp7Tiles ?? tiles)
            if (tiles.any((t) => t.instanceId == tile.instanceId)) tile,
          if (_wp7Tiles != null)
            for (final tile in tiles)
              if (!_wp7Tiles!.any((t) => t.instanceId == tile.instanceId)) tile,
        ],
        cameraViewport: widget.cameraViewport,
        onLaunchApp: widget.onLaunchApp,
        onNavigationHint: widget.onNavigationHint,
        onChanged: _syncWp7Layout,
        onEditModeChanged: (value) {
          isEditMode = value;
          widget.onEditModeChanged?.call(value);
        },
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: isEditMode ? exitEditMode : null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final geometry = StartGridGeometry.forViewport(
            _columns,
            constraints.maxWidth,
          );
          final pitch = geometry.pitch;
          final gap = geometry.spacing;
          final gridWidth = _columns * pitch - gap;
          final gridLeft =
              (constraints.maxWidth - gridWidth) / 2 + _adornerExtent;
          final rows = tiles.fold(
            0,
            (bottom, tile) => math.max(bottom, tile.gridY + tile.heightCells),
          );
          final active = selectedTileId;
          final dark = Theme.of(context).brightness == Brightness.dark;
          return NotificationListener<UserScrollNotification>(
            onNotification: (notification) {
              if (notification.direction != ScrollDirection.idle &&
                  isEditMode &&
                  selectedTileId != null &&
                  draggingTileId == null) {
                setState(() => selectedTileId = null);
              }
              return false;
            },
            child: SingleChildScrollView(
              key: _scrollViewportKey,
              controller: _scrollController,
              clipBehavior: Clip.none,
              child: SizedBox(
                width: constraints.maxWidth,
                height:
                    _topMargin +
                    (rows == 0 ? 0 : rows * pitch - gap) +
                    (widget.onOpenApps == null && !isEditMode
                        ? 0
                        : 50 * uixScale),
                child: OverflowBox(
                  minWidth: constraints.maxWidth + 2 * _adornerExtent,
                  maxWidth: constraints.maxWidth + 2 * _adornerExtent,
                  child: AnimatedScale(
                    duration: isEditMode
                        ? const Duration(milliseconds: 400)
                        : _rearrangeDuration,
                    scale: isEditMode ? _gridScaleInEdit : 1,
                    curve: const UixLog(10),
                    alignment: Alignment.topCenter,
                    child: Stack(
                      key: _stackKey,
                      clipBehavior: Clip.none,
                      children: [
                        for (final tile in tiles)
                          if (tile.instanceId != active)
                            _buildTile(tile, gridLeft, geometry, context),
                        for (final tile in tiles)
                          if (tile.instanceId == active)
                            _buildTile(tile, gridLeft, geometry, context),
                        if (widget.onOpenApps case final open?)
                          Positioned(
                            right: gridLeft - 11 * uixScale,
                            bottom: 5 * uixScale,
                            child: _buildAppListHint(dark, open),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAppListHint(bool dark, VoidCallback open) {
    final button = Opacity(
      opacity: isEditMode ? 0 : 1,
      child: StartImageButton(
        label: 'All apps',
        onPressed: isEditMode ? null : open,
        rest: 'arrownext_${dark ? 'dark' : 'light'}_rest',
        down: 'arrownext_${dark ? 'dark' : 'light'}_down',
      ),
    );
    final transition = _transition;
    if (transition == null ||
        transition.appListHintDurationMs == 0 ||
        MetroSystemThemeData.of(context).version == MetroDesignVersion.wp7) {
      return button;
    }
    return AnimatedBuilder(
      animation: _transitionController,
      builder: (context, child) {
        final opacity = transition.appListHintOpacityAt(
          _transitionController.value *
              _transitionController.duration!.inMicroseconds /
              1000,
        );
        return IgnorePointer(
          ignoring: opacity == 0,
          child: Opacity(opacity: opacity, child: child),
        );
      },
      child: button,
    );
  }

  Widget _buildTile(
    TileModel tile,
    double gridLeft,
    StartGridGeometry geometry,
    BuildContext context,
  ) {
    final cellSize = geometry.pitch;
    final bool isSelected = tile.instanceId == selectedTileId;
    final bool isActuallyDragging =
        (tile.instanceId == draggingTileId) && hasMetDragThreshold;

    double targetOpacity = 1.0;
    if (isEditMode) {
      targetOpacity = isSelected ? 1 : .6;
    }

    final double targetLeft = tile.gridX * cellSize;
    final double targetTop = tile.gridY * cellSize;

    final double left = isActuallyDragging && tile.dragPixelOffset != null
        ? tile.dragPixelOffset!.dx
        : targetLeft;
    final double top = isActuallyDragging && tile.dragPixelOffset != null
        ? tile.dragPixelOffset!.dy
        : targetTop;
    final double width = tile.widthCells * cellSize - geometry.spacing;
    final double height = tile.heightCells * cellSize - geometry.spacing;

    const double expandOffset = _adornerExtent;

    // 提炼浮动状态判断
    final bool isFloating = isEditMode && !isSelected;

    final canDrag = isEditMode && isSelected && _removingTileId == null;
    Offset? gridPosition(Offset position) {
      final box = _stackKey.currentContext?.findRenderObject() as RenderBox?;
      return box?.globalToLocal(position);
    }

    void startDrag(Offset position, _DragInput input) {
      if (gridPosition(position) case final local?) {
        _onDragStart(tile, local, targetLeft, targetTop, input);
      }
    }

    void updateDrag(Offset position, _DragInput input) {
      if (_dragInput == input) _onDragUpdate(tile, position, cellSize);
    }

    void finishDrag(_DragInput input) {
      if (_dragInput == input) _onDragEnd(tile, cellSize);
    }

    void cancelDrag(_DragInput input) {
      if (_dragInput == input && draggingTileId == tile.instanceId) {
        setState(_abandonDrag);
      }
    }

    final tileGestureContent = Listener(
      onPointerDown: (event) => _editPointer ??= event.pointer,
      onPointerUp: (event) {
        if (_editPointer == event.pointer) _editPointer = null;
      },
      onPointerCancel: (event) {
        if (_editPointer != event.pointer) return;
        _editPointer = null;
        // An accepted Flutter pan also sends onEnd when its pointer cancels.
        if (draggingTileId == tile.instanceId) setState(_abandonDrag);
      },
      child: GestureDetector(
        onTap: () {
          if (isEditMode && selectedTileId != tile.instanceId) {
            setState(() {
              selectedTileId = tile.instanceId;
            });
            // 🌟 选中时自动吸附对齐视口
            _ensureTileVisible(tile);
          }
        },
        onLongPressStart: (details) =>
            startDrag(details.globalPosition, _DragInput.hold),
        onLongPressMoveUpdate: (details) =>
            updateDrag(details.globalPosition, _DragInput.hold),
        onLongPressEnd: (_) => finishDrag(_DragInput.hold),
        onLongPressCancel: () => cancelDrag(_DragInput.hold),
        onVerticalDragStart: canDrag
            ? (details) =>
                  startDrag(details.globalPosition, _DragInput.vertical)
            : null,
        onVerticalDragUpdate: canDrag
            ? (details) =>
                  updateDrag(details.globalPosition, _DragInput.vertical)
            : null,
        onVerticalDragEnd: canDrag
            ? (_) => finishDrag(_DragInput.vertical)
            : null,
        onVerticalDragCancel: canDrag
            ? () => cancelDrag(_DragInput.vertical)
            : null,
        onHorizontalDragStart: canDrag
            ? (details) =>
                  startDrag(details.globalPosition, _DragInput.horizontal)
            : null,
        onHorizontalDragUpdate: canDrag
            ? (details) =>
                  updateDrag(details.globalPosition, _DragInput.horizontal)
            : null,
        onHorizontalDragEnd: canDrag
            ? (_) => finishDrag(_DragInput.horizontal)
            : null,
        onHorizontalDragCancel: canDrag
            ? () => cancelDrag(_DragInput.horizontal)
            : null,
        child: AbsorbPointer(
          absorbing: isEditMode,
          // 🌟 重构核心 1：用 TweenAnimationBuilder 在父级处理平滑的透明度过渡
          child: TweenAnimationBuilder<double>(
            duration: _rearrangeDuration,
            curve: _rearrangeCurve,
            tween: Tween<double>(begin: 1.0, end: targetOpacity),
            builder: (context, opacityValue, child) {
              // 终极 3D 摄像机透明度控件
              final opacity = isActuallyDragging
                  ? opacityValue * .85
                  : opacityValue;
              return Opacity(
                opacity: opacity,
                child: GlobalPerspective(
                  // 阻止叠加涂层，只有触发透明度的时候系统才会把坐标拍扁
                  enabled: opacity != 1.0,
                  child: child!,
                ),
              );
            },
            // 🌟 重构核心 2：把原本 LiveTile 里的浮动包装器提到了这里
            child: _RearrangeIdle(
              isFloating: isFloating,
              child: _StartTileContentChange(
                size: tile.currentSize,
                removing: _removingTileId == tile.instanceId,
                onRemoved: () => _finishUnpin(tile.instanceId),
                child: Tile(
                  onTap: widget.onLaunchApp == null
                      ? null
                      : () => widget.onLaunchApp!(tile),
                  child: tile.app.buildTile(tile.currentSize, _columns),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final dark = Theme.of(context).brightness == Brightness.dark;
    final theme = dark ? 'dark' : 'light';
    final resize = switch (tile.currentSize) {
      TileSize.small => 'small',
      TileSize.medium => 'med',
      TileSize.wide => 'large',
    };

    // GridDrag.uix anchors the padded image buttons to the right corners.
    final version = MetroSystemThemeData.of(context).version;
    final (
      size,
      rightOutset,
      topOutset,
      bottomOutset,
      verticalPadding,
    ) = switch ((version, _columns, tile.currentSize)) {
      (MetroDesignVersion.wp81, 6, TileSize.small) => (36.0, 24, 30, 30, 2),
      (MetroDesignVersion.wp81, 6, _) => (36.0, 24, 35, 36, 11),
      (MetroDesignVersion.wp81, _, _) => (43.0, 31, 44, 44, 11),
      _ => (43.0, 32, 45, 45, 11),
    };
    final buttonPadding = EdgeInsets.symmetric(
      horizontal: 11 * uixScale,
      vertical: verticalPadding * uixScale,
    );

    Widget tileContent = Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: expandOffset,
          top: expandOffset,
          right: expandOffset,
          bottom: expandOffset,
          child: tileGestureContent,
        ),
        if (isEditMode &&
            isSelected &&
            !isActuallyDragging &&
            _removingTileId == null) ...[
          Positioned(
            top: expandOffset - topOutset * uixScale,
            right: expandOffset - rightOutset * uixScale,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: targetOpacity,
              child: StartImageButton(
                label: 'Unpin',
                size: size,
                padding: buttonPadding,
                rest: 'unpin_${theme}_rest',
                down: 'unpin_${dark ? 'light' : 'dark'}_rest',
                onPressed: () =>
                    setState(() => _removingTileId = tile.instanceId),
              ),
            ),
          ),
          Positioned(
            bottom: expandOffset - bottomOutset * uixScale,
            right: expandOffset - rightOutset * uixScale,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: targetOpacity,
              child: StartImageButton(
                label: 'Resize',
                size: size,
                padding: buttonPadding,
                rest: 'resize_${resize}_${theme}_rest',
                down: 'resize_${resize}_${theme}_down',
                onPressed: () {
                  setState(() {
                    TileSize nextSize;
                    if (tile.currentSize == TileSize.medium) {
                      nextSize = TileSize.small;
                    } else if (tile.currentSize == TileSize.small) {
                      if (tile.app.supportsWide) {
                        nextSize = TileSize.wide;
                      } else {
                        nextSize = TileSize.medium;
                      }
                    } else {
                      nextSize = TileSize.medium;
                    }

                    final activeTile = tiles.firstWhere(
                      (t) => t.instanceId == tile.instanceId,
                    );
                    final displacement = _GridDisplacement(
                      tiles,
                      activeTile,
                      _columns,
                    );
                    final target = displacement.resizeTarget(nextSize);
                    displacement.place(target, resizing: true);
                    _finalizeLayout();
                    _ensureTileVisible(activeTile);
                  });
                },
              ),
            ),
          ),
        ],
      ],
    );

    final transition = _transition;
    final delay = _transitionDelays[tile.instanceId];
    if (transition != null && delay != null) {
      tileContent = StartTransitionTransform(
        clock: _transitionController,
        transition: transition,
        delay: delay,
        cameraViewport: widget.cameraViewport ?? _scrollViewportKey,
        // Native GridCellPositioner puts X on Content, Y on Root.
        // Root spans from the grid's left edge through this tile's right edge.
        rotationBounds: Rect.fromLTWH(
          expandOffset - left,
          expandOffset,
          left + width,
          math.max(top, 0) + height,
        ),
        child: tileContent,
      );
    }

    return AnimatedPositioned(
      key: tile.key,
      duration: Duration(milliseconds: isActuallyDragging ? 0 : 350),
      curve: const UixLog(150),
      left: gridLeft + left - expandOffset,
      top: _topMargin + top - expandOffset,
      child: SizedBox(
        width: width + expandOffset * 2,
        height: height + expandOffset * 2,

        child: _RearrangeTileScale(
          isEditMode: isEditMode,
          isSelected: isSelected,
          child: tileContent,
        ),
      ),
    );
  }
}

/// GridCell.uix attaches these tracks to Content, inside the edit scale.
class _StartTileContentChange extends StatefulWidget {
  const _StartTileContentChange({
    required this.size,
    required this.removing,
    required this.onRemoved,
    required this.child,
  });

  final TileSize size;
  final bool removing;
  final VoidCallback onRemoved;
  final Widget child;

  @override
  State<_StartTileContentChange> createState() =>
      _StartTileContentChangeState();
}

class _StartTileContentChangeState extends State<_StartTileContentChange>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock =
      AnimationController(vsync: this, value: 1)..addStatusListener((status) {
        if (widget.removing && status == AnimationStatus.completed) {
          widget.onRemoved();
        }
      });
  double _resizeScale = 1;
  double _resizeX = 0;

  @override
  void didUpdateWidget(covariant _StartTileContentChange oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.removing && !oldWidget.removing) {
      _clock.duration = const Duration(milliseconds: 300);
      _clock.forward(from: 0);
    } else if (widget.size != oldWidget.size && !widget.removing) {
      _resizeScale = switch (widget.size) {
        TileSize.small => 1.5,
        _ when oldWidget.size == TileSize.small => .8,
        _ => 1,
      };
      _resizeX = oldWidget.size == TileSize.wide ? 40 * uixScale : 0;
      _clock.duration = const Duration(milliseconds: 350);
      _clock.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _clock,
    builder: (_, child) {
      final t = _clock.value;
      if (widget.removing) {
        final progress = const UixLog(10).transform((t * 1.5).clamp(0.0, 1.0));
        return Opacity(
          opacity: 1 - const UixLog(10).transform(t),
          child: Transform.scale(scale: 1 - .5 * progress, child: child),
        );
      }
      final remainder = 1 - const UixLog(150).transform(t);
      return Transform.translate(
        offset: Offset(_resizeX * remainder, 0),
        child: Transform.scale(
          scale: 1 + (_resizeScale - 1) * remainder,
          alignment: Alignment.topCenter,
          child: child,
        ),
      );
    },
    child: widget.child,
  );
}

// GridCell.uix TokenRearrangeIdle1 and TokenRearrangeIdle2.
class _RearrangeIdle extends StatefulWidget {
  const _RearrangeIdle({required this.isFloating, required this.child});

  final bool isFloating;
  final Widget child;

  @override
  State<_RearrangeIdle> createState() => _RearrangeIdleState();
}

class _RearrangeIdleState extends State<_RearrangeIdle>
    with SingleTickerProviderStateMixin {
  static final _random = math.Random();
  static const _path = [
    Offset.zero,
    Offset(5, -5),
    Offset(10, 10),
    Offset(-5, -5),
    Offset(-10, 5),
    Offset.zero,
  ];

  late final AnimationController _controller;
  Animation<Offset>? _drift;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    if (widget.isFloating) _start();
  }

  void _start() {
    // Both native Next(0, 1) calls return zero and consume a sample.
    _random.nextDouble(); // Always selects TokenRearrangeIdle1.
    final timeScale = 1 + _random.nextDouble() * 2;
    _random.nextDouble(); // Always selects the negative magnitude range.
    final magnitude = -1 + _random.nextDouble() * .5;
    _controller.duration = Duration(
      microseconds: (5 * Duration.microsecondsPerSecond * timeScale).round(),
    );
    _drift = TweenSequence<Offset>([
      for (var i = 0; i < _path.length - 1; i++)
        TweenSequenceItem(
          tween: Tween<Offset>(
            begin: _path[i] * (magnitude * uixScale),
            end: _path[i + 1] * (magnitude * uixScale),
          ).chain(CurveTween(curve: const UixSCurve(10))),
          weight: 1,
        ),
    ]).animate(_controller);
    _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant _RearrangeIdle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isFloating == widget.isFloating) return;
    if (widget.isFloating) {
      _start();
    } else {
      _controller.reset();
      _drift = null;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (_, child) =>
        Transform.translate(offset: _drift?.value ?? Offset.zero, child: child),
    child: widget.child,
  );
}

class _RearrangeTileScale extends StatefulWidget {
  const _RearrangeTileScale({
    required this.isEditMode,
    required this.isSelected,
    required this.child,
  });

  final bool isEditMode, isSelected;
  final Widget child;

  @override
  State<_RearrangeTileScale> createState() => _RearrangeTileScaleState();
}

class _RearrangeTileScaleState extends State<_RearrangeTileScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animatable<double> _track;

  double get _idleScale {
    if (!widget.isEditMode) return 1;
    return widget.isSelected ? 1 / _gridScaleInEdit : .925;
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, value: 1);
    _track = ConstantTween(_idleScale);
  }

  void _play(Animatable<double> track, int milliseconds) {
    _track = track;
    _controller.duration = Duration(milliseconds: milliseconds);
    _controller.forward(from: 0);
  }

  void _press() {
    final scale = _track.evaluate(_controller);
    _play(
      TweenSequence([
        TweenSequenceItem(tween: ConstantTween(scale), weight: 360),
        TweenSequenceItem(
          tween: Tween(
            begin: scale,
            end: 1.05,
          ).chain(CurveTween(curve: const UixExp(10))),
          weight: 600,
        ),
      ]),
      960,
    );
  }

  void _release() {
    if (widget.isEditMode) return;
    _play(
      Tween(
        begin: _track.evaluate(_controller),
        end: 1.0,
      ).chain(CurveTween(curve: const UixLog(10))),
      100,
    );
  }

  @override
  void didUpdateWidget(covariant _RearrangeTileScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isEditMode == widget.isEditMode &&
        oldWidget.isSelected == widget.isSelected) {
      return;
    }
    final start = _track.evaluate(_controller);
    final target = _idleScale;
    if (widget.isEditMode && widget.isSelected) {
      final peak = target * 1.05;
      _play(
        TweenSequence([
          TweenSequenceItem(
            tween: Tween(begin: start, end: peak),
            weight: 75,
          ),
          TweenSequenceItem(
            tween: Tween(begin: peak, end: target),
            weight: 125,
          ),
        ]),
        200,
      );
    } else {
      _play(
        Tween(
          begin: start,
          end: target,
        ).chain(CurveTween(curve: _rearrangeCurve)),
        200,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: widget.isEditMode ? null : (_) => _press(),
    onPointerUp: (_) => _release(),
    onPointerCancel: (_) => _release(),
    child: AnimatedBuilder(
      animation: _controller,
      builder: (_, child) =>
          Transform.scale(scale: _track.evaluate(_controller), child: child),
      child: widget.child,
    ),
  );
}

class StartImageButton extends StatefulWidget {
  const StartImageButton({
    required this.label,
    required this.rest,
    required this.down,
    required this.onPressed,
    this.size = 43,
    this.padding = EdgeInsets.zero,
    this.restColor,
    this.chromaReplacement,
    super.key,
  });

  final String label, rest, down;
  final double size;
  final EdgeInsets padding;
  final Color? restColor, chromaReplacement;
  final VoidCallback? onPressed;

  @override
  State<StartImageButton> createState() => _StartImageButtonState();
}

class _StartImageButtonState extends State<StartImageButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    Widget image = Image.asset(
      '$startAssets/${_pressed ? widget.down : widget.rest}.png',
      width: widget.size * uixScale,
      height: widget.size * uixScale,
      color: _pressed ? null : widget.restColor,
      excludeFromSemantics: true,
    );
    final accent = widget.chromaReplacement;
    if (_pressed && accent != null) {
      // The pressed Search PNG uses the same red accent mask as ShellChrome.
      final light = Theme.of(context).brightness == Brightness.light;
      List<double> channel(double component) => [
        light ? component : 0,
        light ? 0 : 1 - component,
        0,
        0,
        light ? 0 : component * 255,
      ];
      image = ColorFiltered(
        colorFilter: ColorFilter.matrix([
          ...channel(accent.r),
          ...channel(accent.g),
          ...channel(accent.b),
          0,
          0,
          0,
          1,
          0,
        ]),
        child: image,
      );
    }
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: widget.label,
      button: true,
      enabled: widget.onPressed != null,
      onTap: widget.onPressed,
      child: Tile(
        localTiltProjection: true,
        onTap: widget.onPressed,
        onTouch: widget.onPressed == null
            ? null
            : (pressed) => setState(() => _pressed = pressed),
        child: Padding(padding: widget.padding, child: image),
      ),
    );
  }
}
