part of 'start_menu.dart';

// QuickLaunchModel.MenuItems: a wide item consumes a row, otherwise each
// missing side is an explicit drop target. Never repack individual holes.
class _Wp7Row {
  _Wp7Row(this.left, [this.right]);
  TileModel? left, right;
  bool get wide => left?.currentSize == TileSize.wide;
  bool get empty => left == null && right == null;
  bool contains(TileModel item) => left == item || right == item;
  void swap() {
    final old = left;
    left = right;
    right = old;
  }

  void remove(TileModel item) {
    if (left == item) left = null;
    if (right == item) right = null;
  }
}

enum _Edge { top, bottom, left, right }

typedef _Hint = ({int slide, int x, int y});
const _still = (slide: 0, x: 0, y: 0);

class _Wp7Drop {
  const _Wp7Drop(this.row, this.left, this.edge, {this.force = false});
  final _Wp7Row row;
  final bool left, force;
  final _Edge edge;
  bool get top => edge == _Edge.top;
  bool get before => top || edge == _Edge.left;
  bool get horizontal => edge == _Edge.left || edge == _Edge.right;
  TileModel? get target => left ? row.left : row.right;

  // Token.GetPosition. Coordinates are in unzoomed, repeater-local UIX units.
  static _Wp7Drop? probe(List<_Wp7Row> rows, TileModel active, Offset p) {
    if (p.dx < -80 || p.dx >= 450 || rows.isEmpty) return null;
    final index = (p.dy / 185).floor();
    final first = index < 0;
    final force = first || index >= rows.length;
    final row = rows[index.clamp(0, rows.length - 1)];
    final left = row.wide || (force ? first : p.dx < 185);
    final y = p.dy / 185 - index;
    final _Edge edge;
    if (force) {
      edge = first ? _Edge.top : _Edge.bottom;
    } else if (active.currentSize == TileSize.wide) {
      edge = y < .5 ? _Edge.top : _Edge.bottom;
    } else if (row.wide) {
      edge = y < .5
          ? (p.dx < 185 ? _Edge.left : _Edge.top)
          : (p.dx < 185 ? _Edge.bottom : _Edge.right);
    } else if (y < .25) {
      edge = _Edge.top;
    } else if (y > .70) {
      edge = _Edge.bottom;
    } else {
      edge = p.dx < (left ? 98.5 : 271.5) ? _Edge.left : _Edge.right;
    }
    final drop = _Wp7Drop(row, left, edge, force: force);
    return drop.target == active ? null : drop;
  }

  // Token.uix 05c5..09c5. Two members of a row can hint on different axes.
  _Hint hint(TileModel item, TileModel active) {
    if (!row.contains(item) || item == active) return _still;
    if (row.wide) return (slide: 0, x: before ? -1 : 1, y: 0);
    if (force || active.currentSize == TileSize.wide) {
      return (slide: 0, x: top ? -1 : 1, y: 0);
    }
    if (target == null) return _still;
    if (!horizontal) return (slide: 0, x: top ? -1 : 1, y: 0);
    if (row.contains(active) || row.left == null || row.right == null) {
      return (
        slide: (row.contains(active) ? left : before) ? 1 : -1,
        x: 0,
        y: 0,
      );
    }
    if (before) {
      if (item == row.right) return (slide: 0, x: -1, y: 0);
      return left ? (slide: 0, x: 0, y: 1) : (slide: -1, x: 0, y: 0);
    }
    if (item == row.left) return (slide: 0, x: left ? -1 : 1, y: 0);
    return left ? (slide: 1, x: 0, y: 0) : (slide: 0, x: 0, y: -1);
  }

  // QuickLaunchModel.CommitRearrange 0345..0a5f, expressed in pairs
  // instead of changing indices in the flat list after each AddEmpty.
  void commit(List<_Wp7Row> rows, TileModel active) {
    final source = rows.firstWhere((r) => r.contains(active));
    final same = source == row;
    final wide = active.currentSize == TileSize.wide;
    if (same && horizontal) {
      row.swap();
      return;
    }
    source.remove(active);
    final i = rows.indexOf(row);
    if (row.wide || wide || force) {
      final right = row.wide && !wide && (top || edge == _Edge.right);
      rows.insert(
        i + (before ? 0 : 1),
        right ? _Wp7Row(null, active) : _Wp7Row(active),
      );
    } else if (target == null) {
      if (left) {
        row.left = active;
      } else {
        row.right = active;
      }
    } else if (!horizontal) {
      rows.insert(
        i + (top ? 0 : 1),
        left || (same && top) ? _Wp7Row(active) : _Wp7Row(null, active),
      );
    } else if (row.left == null || row.right == null) {
      final other = target!;
      row.left = before ? active : other;
      row.right = before ? other : active;
    } else {
      if (!before) row.swap();
      rows.insert(i + 1, _Wp7Row(row.right));
      if (!left) row.right = active;
      if (left) {
        row.right = row.left;
        row.left = active;
      }
    }
    rows.removeWhere((r) => r.empty);
  }
}

// Separate implicit tracks preserve intermediate rotations on retarget.
class _Wp7DropHint extends StatelessWidget {
  const _Wp7DropHint(this.id, this.hint, this.child);
  final String id;
  final _Hint hint;
  final Widget child;
  static const duration = Duration(milliseconds: 400);
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Offset>(
    tween: Tween(begin: Offset.zero, end: Offset(hint.x * 40.0, hint.y * 40.0)),
    duration: duration,
    builder: (context, angles, child) => GlobalPerspective(
      enabled: angles != Offset.zero,
      child: Transform(
        key: ValueKey('wp7-hint-$id'),
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..rotateX(angles.dx * math.pi / 180)
          ..rotateY(angles.dy * math.pi / 180),
        child: child,
      ),
    ),
    child: TweenAnimationBuilder<double>(
      duration: duration,
      curve: const UixLog(10),
      tween: Tween(begin: 0.0, end: hint.slide * 30 * uixScale),
      builder: (context, dx, child) =>
          Transform.translate(offset: Offset(dx, 0), child: child),
      child: child,
    ),
  );
}
