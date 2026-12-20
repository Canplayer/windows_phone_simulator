part of 'start_menu.dart';

/// StartAssets and ShellControlsAssets dimensions for the WVGA design canvas.
class StartGridGeometry {
  const StartGridGeometry._(this.cellSize, this.spacing);

  factory StartGridGeometry.forViewport(int columns, double viewportWidth) {
    final dense = columns == 6;
    final cellSize = dense ? 66 * uixScale : _gridCell;
    final inset = (dense ? 12 : 24) * uixScale;
    final fittedInset = math.min(
      inset,
      viewportWidth * (inset / (480 * uixScale)),
    );
    final gapRatio = _gridGap / (cellSize + _gridGap);
    final pitch = math.min(
      cellSize + _gridGap,
      (viewportWidth - 2 * fittedInset) / (columns - gapRatio),
    );
    return StartGridGeometry._(pitch * (1 - gapRatio), pitch * gapRatio);
  }

  final double cellSize;
  final double spacing;
  double get pitch => cellSize + spacing;
}

typedef _GridRect = math.Rectangle<int>;
typedef _TileMove = ({TileModel tile, _GridRect destination});
typedef _Displacement = ({int cost, List<_TileMove> moves});

class _GridDisplacement {
  _GridDisplacement(this.tiles, this.active, this.columns)
    : _original = _bounds(active);

  final List<TileModel> tiles;
  final TileModel active;
  final int columns;
  final _GridRect _original;

  static _GridRect _bounds(TileModel tile) =>
      _GridRect(tile.gridX, tile.gridY, tile.widthCells, tile.heightCells);

  bool _fits(_GridRect rect) => rect.left >= 0 && rect.right <= columns;

  List<TileModel> _blockers(_GridRect target, {TileModel? excluding}) => [
    for (final tile in tiles)
      if (tile != active && tile != excluding)
        if (tile.gridX < target.right &&
            tile.gridX + tile.widthCells > target.left &&
            tile.gridY < target.bottom &&
            tile.gridY + tile.heightCells > target.top)
          tile,
  ];

  // GridModel.FindPositionToChangeSizeInto tries the old rectangle's corners
  // before displacing any other cell.
  _GridRect resizeTarget(TileSize size) {
    active.currentSize = size;
    final width = active.widthCells;
    final height = active.heightCells;
    final widthIncrease = width - _original.width;
    final heightIncrease = height - _original.height;

    _GridRect at(int x, int y) =>
        _GridRect(x.clamp(0, columns - width), y, width, height);

    final topLeft = at(_original.left, _original.top);
    final anchors = [
      topLeft,
      if (widthIncrease > 0) at(_original.left - widthIncrease, _original.top),
      if (heightIncrease > 0)
        at(_original.left, _original.top - heightIncrease),
      if (widthIncrease > 0 && heightIncrease > 0)
        at(_original.left - widthIncrease, _original.top - heightIncrease),
    ];
    return anchors.firstWhere(
      (anchor) => _blockers(anchor).isEmpty,
      orElse: () => topLeft,
    );
  }

  void place(_GridRect target, {bool resizing = false}) {
    final blockers = _blockers(target);
    if (blockers.length == 1) {
      final move = _singleMove(blockers.single, target);
      if (move != null) {
        for (final step in move.moves) {
          _setPosition(step.tile, step.destination);
        }
      } else {
        _shiftRows(target, blockers, resizing);
      }
    } else if (blockers.isNotEmpty &&
        (target.width == columns || !_moveBlock(target, blockers, resizing))) {
      _shiftRows(target, blockers, resizing);
    }
    _setPosition(active, target);
  }

  static void _setPosition(TileModel tile, _GridRect rect) {
    tile.gridX = rect.left;
    tile.gridY = rect.top;
  }

  _Displacement? _singleMove(TileModel tile, _GridRect target) {
    final rect = _bounds(tile);
    final right = rect.left >= target.left
        ? _tryMove(tile, target.right - rect.left, 0)
        : null;
    final left = rect.right <= target.right
        ? _tryMove(tile, target.left - rect.right, 0)
        : null;
    if (right != null && (left == null || right.cost <= left.cost)) {
      return right;
    }
    if (left != null) return left;

    final down = rect.top >= target.top
        ? _tryMove(tile, 0, target.bottom - rect.top)
        : null;
    final up = rect.bottom <= target.bottom
        ? _tryMove(tile, 0, target.top - rect.bottom)
        : null;
    if (up == null || down == null) return up ?? down;
    if (up.cost == down.cost) {
      return up.moves.last.destination.top < 0 ? down : up;
    }
    return up.cost < down.cost ? up : down;
  }

  // Each candidate is evaluated against the same grid. Only the winning
  // candidate writes coordinates, in reverse order from the tail to the root.
  _Displacement? _tryMove(TileModel first, int dx, int dy) {
    final distance = dx.abs() + dy.abs();
    final moves = <_TileMove>[];
    var tile = first;
    while (true) {
      final rect = _bounds(tile);
      final destination = _GridRect(
        rect.left + dx,
        rect.top + dy,
        rect.width,
        rect.height,
      );
      if (!_fits(destination)) return null;
      if (moves.isNotEmpty &&
          (moves.length * distance > 2 ||
              rect.width > first.widthCells ||
              rect.height > first.heightCells ||
              destination.top < 0)) {
        return null;
      }

      final blockers = _blockers(destination, excluding: tile);
      moves.add((tile: tile, destination: destination));
      if (blockers.isEmpty) {
        return (cost: distance * moves.length, moves: moves.reversed.toList());
      }
      if (blockers.length != 1) return null;
      tile = blockers.single;
    }
  }

  bool _moveBlock(_GridRect target, List<TileModel> blockers, bool resizing) {
    final bounds = blockers.map(_bounds);
    if (!bounds.every(target.containsRectangle)) return false;
    final block = bounds.reduce((first, next) => first.boundingBox(next));
    bool isEmpty(_GridRect rect) => _fits(rect) && _blockers(rect).isEmpty;

    final left = _GridRect(
      target.left - block.width,
      block.top,
      block.width,
      block.height,
    );
    final right = _GridRect(target.right, block.top, block.width, block.height);
    final leftFree = isEmpty(left);
    final rightFree = isEmpty(right);
    _GridRect destination;
    if (leftFree || rightFree) {
      destination = rightFree && (!leftFree || _original == right)
          ? right
          : left;
    } else {
      final up = _GridRect(
        block.left,
        target.top - block.height,
        block.width,
        block.height,
      );
      final down = _GridRect(
        block.left,
        target.bottom,
        block.width,
        block.height,
      );
      final upFree = (!resizing || up.top >= 0) && isEmpty(up);
      final downFree = isEmpty(down);
      if (!upFree && !downFree) return false;
      destination = upFree && (!downFree || _original == up) ? up : down;
    }

    final dx = destination.left - block.left;
    final dy = destination.top - block.top;
    for (final tile in blockers) {
      tile.gridX += dx;
      tile.gridY += dy;
    }
    return true;
  }

  void _shiftRows(_GridRect target, List<TileModel> blockers, bool resizing) {
    var beforeRow = target.bottom - 1;
    var afterRow = target.top - 1;
    var beforeAmount = 0;
    var afterAmount = 0;
    final center = target.top + target.height ~/ 2;
    var canSplit = target.height > 1 && !resizing;

    for (final tile in blockers) {
      final rect = _bounds(tile);
      canSplit &= rect.top == center || rect.bottom == center;
      if (rect.top < target.top) {
        beforeAmount = math.min(beforeAmount, target.top - rect.bottom);
      } else {
        afterAmount = math.max(afterAmount, target.bottom - rect.top);
      }
    }
    if (canSplit && beforeAmount == 0 && afterAmount == target.height) {
      beforeAmount = -(afterAmount ~/ 2);
      afterAmount += beforeAmount;
      beforeRow = center;
      afterRow = center - 1;
    }

    if (beforeAmount != 0) {
      for (final tile in tiles) {
        if (tile != active && tile.gridY < beforeRow) {
          tile.gridY += beforeAmount;
        }
      }
    }
    if (afterAmount != 0 && _blockers(target).isNotEmpty) {
      for (final tile in tiles) {
        if (tile != active && tile.gridY > afterRow) {
          tile.gridY += afterAmount;
        }
      }
    }
  }
}
