import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:metro_ui/animations.dart';
import 'package:metro_ui/metro_theme_extensions.dart';
import 'package:metro_ui/metro_page_push.dart';
import 'package:metro_ui/page.dart';
import 'package:metro_ui/page_scaffold.dart';
import 'package:metro_ui/uix_metrics.dart';
import 'package:metro_ui/uix_typography.dart';
import 'package:metro_ui/widgets/context_menu.dart';
import 'package:metro_ui/widgets/search_bar.dart';
import 'package:metro_ui/widgets/tile.dart';
import 'package:metro_ui/widgets/uix_text.dart';
import 'package:metro_ui/widgets/panorama.dart';

import 'app_registry.dart';
import 'simulator_settings.dart';
import 'start_menu.dart';
import 'start_menu_motion.dart';

part 'start_menu_navigation.dart';

class LauncherPage extends StatefulWidget {
  const LauncherPage({super.key, this.startMenuColumns = 4});

  final int startMenuColumns;

  @override
  State<LauncherPage> createState() => _LauncherPageState();
}

class _LauncherPageState extends State<LauncherPage>
    with SingleTickerProviderStateMixin {
  final _cameraViewport = GlobalKey();
  final _startMenuKey = GlobalKey<StartMenuState>();
  final _wp7ArrowKey = GlobalKey<_Wp7PaneArrowState>();
  final _scaffoldKey = GlobalKey<MetroPageScaffoldState>();
  final _panes = ScrollController();
  final _appsScroll = ScrollController();
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  late final _appsMotion = AnimationController(vsync: this);
  StartTileTransition? _appsTransition;
  Map<String, double> _appDelays = {};
  bool _editing = false;
  bool _searching = false;
  bool _openingApp = false;
  bool _appsSceneAnimating = false;
  bool _wp7ArrowVisible = true;
  int _pane = 0;
  MetroDesignVersion? _layoutVersion;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final version = MetroSystemThemeData.of(context).version;
    if (_layoutVersion == version) return;
    final hadLayout = _layoutVersion != null;
    _layoutVersion = version;
    if (!hadLayout) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _panes.hasClients) {
        _panes.jumpTo(_pane == 0 ? 0 : _panes.position.maxScrollExtent);
      }
    });
  }

  late final List<TileModel> _initialTiles = [
    for (final app in AppRegistry().apps)
      if (app.id == 'com.ms.phone' ||
          app.id == 'com.ms.people' ||
          app.id == 'com.ms.photo')
        TileModel(
          instanceId: app.id,
          app: app,
          currentSize: app.id == 'com.ms.photo'
              ? TileSize.wide
              : TileSize.medium,
          gridX: app.id == 'com.ms.people' ? 2 : 0,
          gridY: app.id == 'com.ms.photo' ? 2 : 0,
        ),
  ];

  Future<void> _showPane(int index) async {
    if (!_panes.hasClients) return;
    final target = index == 0 ? 0.0 : _panes.position.maxScrollExtent;
    setState(() => _pane = index);
    if ((_panes.offset - target).abs() > .01) {
      await _panes.animateTo(
        target,
        duration: const Duration(milliseconds: 800),
        curve: const UixLog(300),
      );
    }
  }

  double get _appListExternalTop =>
      (_searching
          ? switch (MetroSystemThemeData.of(context).version) {
              MetroDesignVersion.wp7 => 93,
              MetroDesignVersion.wp8 => 95,
              MetroDesignVersion.wp81 => 73,
            }
          : 32) *
      uixScale;

  double get _appListTop => _searching
      ? switch (MetroSystemThemeData.of(context).version) {
          MetroDesignVersion.wp7 => 23 * uixScale,
          MetroDesignVersion.wp8 => 0,
          MetroDesignVersion.wp81 => 24 * uixScale,
        }
      : switch (MetroSystemThemeData.of(context).version) {
          MetroDesignVersion.wp7 => 61 * uixScale,
          MetroDesignVersion.wp8 => 62 * uixScale,
          MetroDesignVersion.wp81 => 24 * uixScale,
        };

  void _showSearch() {
    if (_appsScroll.hasClients) _appsScroll.jumpTo(0);
    setState(() => _searching = true);
    _searchFocus.requestFocus();
  }

  void _closeSearch() {
    _searchFocus.unfocus();
    _search.clear();
    setState(() => _searching = false);
  }

  bool get _canGoBack => _editing || _searching || _pane == 1;

  Future<bool> _back() async {
    if (_searching) {
      _closeSearch();
    } else if (_editing) {
      _startMenuKey.currentState?.exitEditMode();
    } else if (_pane == 1) {
      await _showPane(0);
    }
    return false;
  }

  Future<void> _launchApp(App app, {String? tileId}) async {
    if (_openingApp) return;
    setState(() => _openingApp = true);
    try {
      _searchFocus.unfocus();
      await metroPagePush(
        context,
        MetroPageRoute(builder: (_) => app.page),
        dataToPass: (id: tileId ?? app.id, isTile: tileId != null),
        scaffoldKey: _scaffoldKey,
      );
    } finally {
      if (mounted) setState(() => _openingApp = false);
    }
  }

  List<App> get _apps {
    final term = _search.text.trim().toLowerCase();
    return AppRegistry().apps
        .where((app) => app.name.toLowerCase().contains(term))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  int get _startMenuColumns =>
      SimulatorSettingsScope.maybeOf(context)?.settings.startMenuColumns ??
      widget.startMenuColumns;

  Future<void> _animateApps(
    StartTileTransition transition, {
    String? clickedId,
  }) async {
    final cameraViewport = _cameraViewport.currentContext?.findRenderObject();
    if (!_appsScroll.hasClients ||
        cameraViewport is! RenderBox ||
        !cameraViewport.hasSize) {
      return;
    }
    final grid = StartGridGeometry.forViewport(
      _startMenuColumns,
      cameraViewport.size.width,
    );
    transition = transition.forVersion(
      MetroSystemThemeData.of(context).version,
      appList: true,
    );
    final scroll = _appsScroll.position;
    final viewport = scroll.viewportDimension;
    final apps = _apps;
    final delays = <String, double>{};
    for (var index = 0; index < apps.length; index++) {
      final id = apps[index].id;
      final listTop = _appListTop;
      final rowTop = listTop + index * 74 * uixScale - scroll.pixels;
      if (id != clickedId &&
          (rowTop >= viewport || rowTop + 62 * uixScale <= 0)) {
        continue;
      }
      delays[id] = transition.delayForApp(
        topInViewport: rowTop + _appListExternalTop,
        viewportHeight: viewport + _appListExternalTop,
        cellSize: grid.cellSize,
        cellSpacing: grid.spacing,
        clicked: id == clickedId,
      );
    }
    if (delays.isEmpty) return;
    final milliseconds = delays.values.reduce(math.max) + transition.durationMs;
    setState(() {
      _appsTransition = transition;
      _appsSceneAnimating = true;
      _appDelays = delays;
      _appsMotion.duration = Duration(
        microseconds: (milliseconds * 1000).round(),
      );
    });
    try {
      await _appsMotion.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    } finally {
      if (mounted) setState(() => _appsSceneAnimating = false);
    }
  }

  void _pinApp(App app) {
    final grid = _startMenuKey.currentState;
    if (grid == null || grid.isPinned(app)) return;
    if (_searching) _closeSearch();
    grid.pinApp(app);
    _showPane(0);
  }

  @override
  void dispose() {
    _panes.dispose();
    _appsScroll.dispose();
    _search.dispose();
    _searchFocus.dispose();
    _appsMotion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MetroPageScaffold(
    key: _scaffoldKey,
    enableZAxisEffect: true,
    disableDefaultPushAnimation: true,
    disableDefaultPopAnimation: true,
    disableDefaultPopNextAnimation: true,
    disableDefaultPushNextAnimation: true,
    onDidPush: () async {
      await _startMenuKey.currentState?.startPushAnimations();
    },
    onDidPushNext: <T>(T target) async {
      setState(() => _wp7ArrowVisible = false);
      if (target case (id: final String id, isTile: true)) {
        await _startMenuKey.currentState?.startPushNextAnimations(id);
      } else if (target case (id: final String id, isTile: false)) {
        await _animateApps(StartTileTransition.forwardOut, clickedId: id);
      }
    },
    onDidPopNext: () async {
      setState(() => _wp7ArrowVisible = true);
      if (_pane == 0) {
        await _startMenuKey.currentState?.startPopNextAnimations();
      } else {
        await _animateApps(StartTileTransition.backwardIn);
      }
    },
    backButtonVisibility: _searching
        ? MetroBackButtonVisibility.show
        : MetroBackButtonVisibility.hide,
    softwareBackButtonRect: const Rect.fromLTWH(
      12 * uixScale,
      40 * uixScale,
      60 * uixScale,
      60 * uixScale,
    ),
    onWillPop: _canGoBack ? _back : null,
    body: ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse},
      ),
      child: Stack(
        key: _cameraViewport,
        fit: StackFit.expand,
        children: [
          _buildPanes(context),
          if (MetroSystemThemeData.of(context).version ==
              MetroDesignVersion.wp7)
            _Wp7PaneArrow(
              key: _wp7ArrowKey,
              pane: _pane,
              pageScroll: _panes,
              inAppTransition: !_wp7ArrowVisible,
              visible: !_editing && !_searching && _wp7ArrowVisible,
              onPressed: () => _showPane(_pane == 0 ? 1 : 0),
            ),
        ],
      ),
    ),
  );

  Widget _buildPanes(BuildContext context) {
    final start = StartMenu(
      key: _startMenuKey,
      initialTiles: _initialTiles,
      columns: _startMenuColumns,
      cameraViewport: _cameraViewport,
      onOpenApps: () => _showPane(1),
      onNavigationHint: () => _wp7ArrowKey.currentState?.hint(),
      onLaunchApp: (tile) => _launchApp(tile.app, tileId: tile.instanceId),
      onEditModeChanged: (value) => setState(() => _editing = value),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wp7 =
            MetroSystemThemeData.of(context).version == MetroDesignVersion.wp7;
        final appWidth = constraints.maxWidth - (wp7 ? 93 * uixScale : 0);
        // The panorama has hard stops. Restore Metro Accordion for the
        // vertical scrollers inside both panes.
        final lists = ScrollConfiguration.of(context);
        return ScrollConfiguration(
          behavior: lists.copyWith(
            physics: const ClampingScrollPhysics(),
            overscroll: false,
            scrollbars: false,
          ),
          child: SingleChildScrollView(
            controller: _panes,
            scrollDirection: Axis.horizontal,
            physics: _editing || _searching
                ? const NeverScrollableScrollPhysics()
                : PanoramaScrollPhysics(
                    isInfinite: false,
                    snapCurve: const UixLog(300),
                    snapDuration: const Duration(milliseconds: 800),
                    resolveTarget: (pixels, velocity) {
                      if (!_panes.hasClients) {
                        return 0;
                      }
                      final end = _panes.position.maxScrollExtent;
                      if (velocity.abs() >= 200) return velocity > 0 ? end : 0;
                      // Native Panorama compares visible widths. For the 387-wide
                      // WP7 apps pane this threshold is still half the viewport,
                      // not half the 387-unit travel.
                      return pixels > constraints.maxWidth / 2 ? end : 0;
                    },
                    onTargetCalculated: (target) {
                      final pane = target > .01 ? 1 : 0;
                      if (_pane == pane) return;
                      scheduleMicrotask(() {
                        if (mounted && _pane != pane) {
                          setState(() => _pane = pane);
                        }
                      });
                    },
                  ),
            child: ScrollConfiguration(
              behavior: lists,
              child: SizedBox(
                width: constraints.maxWidth + appWidth,
                height: constraints.maxHeight,
                // WP7 ApplicationsPage extends 93 units into the arrow gutter.
                // Keep this area inside the hit-test bounds, including in search.
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: constraints.maxWidth,
                      child: start,
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      bottom: 0,
                      width: constraints.maxWidth,
                      child: _buildApps(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildApps(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final light = Theme.of(context).brightness == Brightness.light;
    final term = _search.text.trim().toLowerCase();
    final apps = _apps;
    final version = MetroSystemThemeData.of(context).version;
    final wp81 = version == MetroDesignVersion.wp81;
    return Stack(
      children: [
        Positioned.fill(
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 100),
            curve: const UixLog(150),
            padding: EdgeInsets.only(
              top: _appListExternalTop,
              left:
                  (_searching
                      ? 24
                      : MetroSystemThemeData.of(context).version ==
                            MetroDesignVersion.wp81
                      ? 86
                      : MetroSystemThemeData.of(context).version ==
                            MetroDesignVersion.wp7
                      ? 98
                      : 90) *
                  uixScale,
              right: 0,
            ),
            child: ListView.separated(
              // Scene transitions escape the inset viewport. Normal list
              // scrolling still clips cached rows below the search controls.
              clipBehavior: _appsSceneAnimating ? Clip.none : Clip.hardEdge,
              key: const PageStorageKey('start-apps'),
              controller: _appsScroll,
              padding: EdgeInsets.only(
                top: _appListTop,
                bottom:
                    MetroSystemThemeData.of(context).version ==
                        MetroDesignVersion.wp81
                    ? 100 * uixScale
                    : 0,
              ),
              itemCount: apps.isEmpty && term.isNotEmpty ? 1 : apps.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12 * uixScale),
              itemBuilder: (_, index) => apps.isEmpty
                  ? const UixText('No results', boundsType: UixTextBounds.tight)
                  : _appRow(apps[index], scheme),
            ),
          ),
        ),
        if (_searching)
          Positioned(
            top: 42 * uixScale,
            left: 86 * uixScale,
            right: 24 * uixScale,
            child: MetroSearchBar(
              controller: _search,
              focusNode: _searchFocus,
              backgroundImage: AssetImage(
                'images/wp8_phone/editbox_${light ? 'light' : 'dark'}.png',
              ),
              onChanged: (_) {
                if (_appsScroll.hasClients) _appsScroll.jumpTo(0);
                setState(() {});
              },
            ),
          )
        else if (version == MetroDesignVersion.wp7)
          // Styles slots 0x13/0x14: (-93,155) from the pane, then (26,12).
          Positioned(
            top: 155 * uixScale,
            left: 0,
            child: AnimatedBuilder(
              animation: _panes,
              child: _Wp7SearchButton(onPressed: _showSearch),
              builder: (context, child) {
                final end =
                    _panes.hasClients && _panes.position.hasContentDimensions
                    ? _panes.position.maxScrollExtent
                    : 0.0;
                final progress = end > 0
                    ? (_panes.offset / end).clamp(0.0, 1.0)
                    : 0.0;
                return IgnorePointer(
                  ignoring: progress == 0,
                  child: Opacity(opacity: progress, child: child),
                );
              },
            ),
          )
        else
          // HitTestMargins expand the target without moving the image.
          Positioned(
            top: (wp81 ? 56 - 13 : 72) * uixScale,
            left: (wp81 ? 25 - 13 : 14 - 24) * uixScale,
            child: StartImageButton(
              label: 'Search apps',
              onPressed: _showSearch,
              rest: 'search_rest',
              restColor: scheme.onSurface,
              down: light ? 'search_light_down' : 'search_down',
              chromaReplacement: scheme.primary,
              size: wp81 ? 43 : 45,
              padding: wp81
                  ? const EdgeInsets.all(13 * uixScale)
                  : const EdgeInsets.fromLTRB(
                      24 * uixScale,
                      0,
                      24 * uixScale,
                      24 * uixScale,
                    ),
            ),
          ),
      ],
    );
  }

  Widget _appRow(App app, ColorScheme scheme) {
    // Evaluated when the list is revealed after pinning/editing.
    final pinned =
        _startMenuKey.currentState?.isPinned(app) ??
        _initialTiles.any((tile) => tile.app.id == app.id);
    final row = MetroContextMenu(
      key: ValueKey(app.id),
      menu: MetroContextMenuItem(
        onTap: pinned ? null : () => _pinApp(app),
        child: const Text('pin to start'),
      ),
      child: Tile(
        onTap: () => _launchApp(app),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 62 * uixScale,
              child: ColoredBox(
                color: app.themeColor ?? scheme.primary,
                child: Center(child: app.icon),
              ),
            ),
            SizedBox(
              width:
                  (MetroSystemThemeData.of(context).version ==
                          MetroDesignVersion.wp81
                      ? 18
                      : 17) *
                  uixScale,
            ),
            Expanded(
              child: UixText(
                app.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                boundsType: UixTextBounds.tight,
                style: TextStyle(
                  fontSize: uixFontSize(24),
                  fontWeight: UixFontWeight.semiLight,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final delay = _appDelays[app.id];
    final transition = _appsTransition;
    return transition == null || delay == null
        ? row
        : LayoutBuilder(
            builder: (context, constraints) {
              const gutter = 93 * uixScale;
              // ApplicationsPage: Root.Margin.Left=-gutter and Padding.Left=gutter.
              // Keep the face in place while rotating the expanded native Root.
              return StartTransitionTransform(
                rotationBounds: Rect.fromLTWH(
                  -gutter,
                  0,
                  constraints.maxWidth + gutter,
                  62 * uixScale,
                ),
                clock: _appsMotion,
                transition: transition,
                delay: delay,
                cameraViewport: _cameraViewport,
                appList: true,
                child: row,
              );
            },
          );
  }
}
