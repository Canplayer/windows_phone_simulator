part of 'people.dart';

// RECENTLIST.UIX RecentItemUI 0x34a..0x42a and 0x7a0..0x918.
// Only the visible recent pane starts its per-item idle timers.
class _RecentTile extends StatefulWidget {
  const _RecentTile({
    super.key,
    required this.id,
    required this.name,
    required this.active,
    required this.onTap,
    required this.pool,
  });
  final int id;
  final String name;
  final bool active;
  final VoidCallback onTap;
  final _RecentPool pool;
  @override
  State<_RecentTile> createState() => _RecentTileState();
}

class _RecentPool {
  final random = math.Random();
  int running = 0;
  _RecentPool(this.items);
  final List<int> items;
}

class _RecentTileState extends State<_RecentTile>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  );
  Timer? _timer;
  bool _active = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_RecentTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final active =
        widget.active &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (_active == active) return;
    _active = active;
    if (active) {
      _schedule();
    } else {
      _stop();
    }
  }

  void _stop() {
    _timer?.cancel();
    if (_clock.isAnimating) {
      widget.pool.running--;
      _clock.reset();
    }
  }

  void _schedule() {
    final pool = widget.pool;
    _timer = Timer(Duration(milliseconds: pool.random.nextInt(15000)), () {
      if (pool.running >= pool.items.length ~/ 2) {
        _schedule();
        return;
      }
      pool.running++;
      _clock.forward(from: 0).then((_) {
        pool.running--;
        if (mounted && _active) _schedule();
      });
    });
  }

  @override
  void dispose() {
    _stop();
    _clock.dispose();
    super.dispose();
  }

  double _value(double t, List<(double, double)> keys) {
    for (var i = 1; i < keys.length; i++) {
      final (end, to) = keys[i];
      if (t > end) continue;
      final (start, from) = keys[i - 1];
      return from +
          (to - from) *
              const UixLog(150).transform((t - start) / (end - start));
    }
    return keys.last.$2;
  }

  @override
  Widget build(BuildContext context) => Tile(
    onTap: widget.onTap,
    child: SizedBox.square(
      dimension: 173 * _s,
      child: ClipRect(
        child: ColoredBox(
          color: Theme.of(context).colorScheme.primary,
          child: AnimatedBuilder(
            animation: _clock,
            child: _photo(widget.id),
            builder: (context, photo) {
              final t = _clock.value * 16;
              final nameY = _value(t, const [
                (0, -173),
                (2, -173),
                (3, -89),
                (6, -89),
                (7, 0),
                (11, 0),
                (12.2, -173),
                (16, -173),
              ]);
              final photoY = _value(t, const [
                (0, 0),
                (1.9, 0),
                (3, 84),
                (5.95, 84),
                (7, 173),
                (11.05, 173),
                (12.2, 0),
                (16, 0),
              ]);
              return Stack(
                fit: StackFit.expand,
                children: [
                  Transform.translate(
                    offset: Offset(0, nameY * _s),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12 * _s,
                        vertical: 10 * _s,
                      ),
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: _text(widget.name, 24, color: _white, lines: 2),
                      ),
                    ),
                  ),
                  Transform.translate(
                    offset: Offset(0, photoY * _s),
                    child: photo,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
