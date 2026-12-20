import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:metro_ui/animated_widgets.dart';
import 'package:metro_ui/animations.dart';
import 'package:metro_ui/metro_theme_extensions.dart';
import 'package:metro_ui/uix_metrics.dart';

import 'global_perspective.dart';

enum StartTileTransition {
  forwardIn(350, -130, 0, UixEaseIn(10, .5)),
  forwardOut(167, 0, 50, UixExp(100)),
  backwardIn(250, 80, 0, UixLog(10)),
  wp81ForwardIn(300, -80, 0, UixLog(150), pivotX: -.1, pivotDepth: 100),
  wp81ForwardOut(128, 0, 50, UixExp(150), pivotX: -.1, pivotDepth: 50),
  wp81BackwardIn(300, 50, 0, UixLog(150), pivotX: .1, pivotDepth: 100),
  wp81AppBackwardIn(300, 50, 0, UixLog(150), pivotX: .1, pivotDepth: 100);

  const StartTileTransition(
    this.durationMs,
    this.startDegrees,
    this.endDegrees,
    this.curve, {
    this.pivotX,
    this.pivotDepth = 0,
  });

  final int durationMs;
  final double startDegrees, endDegrees;
  final Curve curve;
  final double? pivotX;
  final double pivotDepth;

  static const clickedDelayMs = 350;

  StartTileTransition forVersion(
    MetroDesignVersion version, {
    bool appList = false,
  }) {
    if (version != MetroDesignVersion.wp81) return this;
    return switch (this) {
      forwardIn => wp81ForwardIn,
      forwardOut => wp81ForwardOut,
      backwardIn => appList ? wp81AppBackwardIn : wp81BackwardIn,
      _ => this,
    };
  }

  bool get _isForwardOut => this == forwardOut || this == wp81ForwardOut;

  // GridAdapter attaches AppListHintNavigateTo to the All apps arrow.
  int get appListHintDurationMs => switch (this) {
    forwardIn || wp81ForwardIn => 550,
    backwardIn || wp81BackwardIn => 350,
    _ => 0,
  };

  double appListHintOpacityAt(double milliseconds) {
    final end = appListHintDurationMs;
    return end == 0 ? 1 : ((milliseconds - end + 100) / 100).clamp(0.0, 1.0);
  }

  // TileGridCellPositioner adds a column delay to the Y-based feathering.
  // The Flutter viewport supplies the bounds of the native area of interest.
  double delayFor({
    required int column,
    required int columns,
    required double topInViewport,
    required double viewportHeight,
    required double cellSize,
    required double cellSpacing,
    required bool clicked,
  }) {
    if (_isForwardOut && clicked) return clickedDelayMs.toDouble();
    final xDelay = math.max(0, columns - 1 - column) * 25;
    return xDelay +
        _featherDelay(
          topInViewport,
          viewportHeight,
          25 / cellSize,
          2 * cellSize - cellSpacing,
        );
  }

  double delayForApp({
    required double topInViewport,
    required double viewportHeight,
    required double cellSize,
    required double cellSpacing,
    required bool clicked,
  }) {
    if (_isForwardOut && clicked) return clickedDelayMs.toDouble();
    return _featherDelay(
      topInViewport,
      viewportHeight,
      20 / (62 * uixScale),
      2 * cellSize - cellSpacing,
    );
  }

  double _featherDelay(
    double topInViewport,
    double viewportHeight,
    double millisecondsPerPixel,
    double originInset,
  ) {
    final origin = viewportHeight - originInset;
    return ((origin - topInViewport) * millisecondsPerPixel).clamp(
      0.0,
      viewportHeight * millisecondsPerPixel,
    );
  }

  double rotationAt(double milliseconds) {
    final t = (milliseconds / durationMs).clamp(0.0, 1.0);
    final degrees =
        startDegrees + (endDegrees - startDegrees) * curve.transform(t);
    return degrees * math.pi / 180;
  }

  double opacityAt(double milliseconds) => switch (this) {
    forwardIn ||
    wp81ForwardIn ||
    wp81BackwardIn => (milliseconds / 10).clamp(0.0, 1.0),
    wp81AppBackwardIn => ((milliseconds - 30) / 120).clamp(0.0, 1.0),
    backwardIn => ((milliseconds - 10) / 10).clamp(0.0, 1.0),
    forwardOut => (167 - milliseconds).clamp(0.0, 1.0),
    wp81ForwardOut => ((128 - milliseconds) / 2).clamp(0.0, 1.0),
  };
}

/// Shared opacity and scene rotation for the GridAdapter and ApplicationsPage.
class StartTransitionTransform extends StatelessWidget {
  const StartTransitionTransform({
    super.key,
    required this.clock,
    required this.transition,
    required this.delay,
    required this.child,
    required this.cameraViewport,
    this.rotationBounds,
    this.appList = false,
  });

  final AnimationController clock;
  final StartTileTransition transition;
  final double delay;
  final GlobalKey cameraViewport;

  /// Bounds of the native rotation Root, not just the visible tile face.
  final Rect? rotationBounds;
  final bool appList;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: clock,
    builder: (context, child) {
      final elapsed = clock.value * clock.duration!.inMicroseconds / 1000;
      final localTime = elapsed - delay;
      final opacity = transition.opacityAt(localTime);
      final rotation = transition.rotationAt(localTime);
      return IgnorePointer(
        ignoring: clock.isAnimating || opacity == 0,
        child: Opacity(
          opacity: opacity,
          child:
              MetroSystemThemeData.of(context).version == MetroDesignVersion.wp7
              ? GlobalPerspective(
                  enabled: rotation != 0,
                  child: LeftEdgeRotateAnimation(
                    rotation: rotation,
                    child: child!,
                  ),
                )
              : _StartProjection(
                  viewportKey: cameraViewport,
                  rotationBounds: rotationBounds,
                  pivotX: transition.pivotX ?? (appList ? 0 : -.3),
                  pivotZ: transition.pivotDepth * uixScale,
                  rotation: rotation,
                  child: child,
                ),
        ),
      );
    },
    child: child,
  );
}

class _StartProjection extends SingleChildRenderObjectWidget {
  const _StartProjection({
    required this.viewportKey,
    required this.rotationBounds,
    required this.pivotX,
    required this.pivotZ,
    required this.rotation,
    super.child,
  });

  final GlobalKey viewportKey;
  final Rect? rotationBounds;
  final double pivotX;
  final double pivotZ;
  final double rotation;

  @override
  _RenderStartProjection createRenderObject(BuildContext context) =>
      _RenderStartProjection(this);

  @override
  void updateRenderObject(BuildContext context, _RenderStartProjection box) {
    box
      ..configuration = this
      ..markNeedsPaint();
  }
}

class _RenderStartProjection extends RenderProxyBox {
  _RenderStartProjection(this.configuration);

  _StartProjection configuration;

  Matrix4? _projection() {
    final rotation = configuration.rotation;
    if (rotation == 0) return null;
    final viewport = configuration.viewportKey.currentContext
        ?.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize || viewport.size.isEmpty) {
      return null;
    }

    final center = globalToLocal(
      viewport.localToGlobal(viewport.size.center(Offset.zero)),
    );
    final bounds = configuration.rotationBounds ?? (Offset.zero & size);
    final pivotX = bounds.left + configuration.pivotX * bounds.width;
    final pivotZ = configuration.pivotZ;
    final perspective = Matrix4.identity()
      ..setEntry(
        3,
        2,
        uixCameraPerspective(viewport.size.width, viewport.size.height),
      );
    final matrix = Matrix4.identity()
      ..translateByDouble(center.dx, center.dy, 0, 1)
      ..multiply(perspective)
      ..translateByDouble(pivotX - center.dx, -center.dy, pivotZ, 1)
      ..rotateY(rotation)
      ..translateByDouble(-pivotX, 0, -pivotZ, 1);

    // Project the tile's plane once. Keep its output on z=0 for MetroApp's
    // outer camera, including when the opacity layer is elided at alpha=1.
    for (final index in [0, 1, 3]) {
      matrix.setEntry(2, index, 0);
      matrix.setEntry(index, 2, 0);
    }
    matrix.setEntry(2, 2, 1);
    return matrix;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final matrix = _projection();
    if (matrix == null) {
      super.paint(context, offset);
      return;
    }
    context.pushTransform(needsCompositing, offset, matrix, super.paint);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final matrix = _projection();
    if (matrix != null) transform.multiply(matrix);
  }
}
