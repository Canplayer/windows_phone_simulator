part of 'people.dart';

/// StartMenu!TileTemplatePeople delegates the medium and wide cases to
/// ShellControls!FlipGrids. The small face uses START.TILE.PEOPLE.SMALL.PNG.
class PeopleTile extends StatelessWidget {
  const PeopleTile({super.key});
  @override
  Widget build(BuildContext context) {
    final metrics = StartTileMetrics.of(context);
    if (metrics.small) {
      return ColoredBox(
        color: metrics.system.highContrast
            ? const Color(0xff000000)
            : metrics.background,
        child: Image.asset('$_assets/small.png', fit: BoxFit.contain),
      );
    }
    return _FlipGrid(
      key: ValueKey(metrics.wide),
      columns: metrics.wide ? 6 : 3,
    );
  }
}

typedef _Face = ({int id, int quadrant, int shade});

class _FlipGrid extends StatefulWidget {
  const _FlipGrid({super.key, required this.columns});
  final int columns;
  @override
  State<_FlipGrid> createState() => _FlipGridState();
}

class _FlipGridState extends State<_FlipGrid> {
  // FLIPGRIDS.UIX 1430..1676 and 1805..1d21. Top-left index of each 2x2 span.
  static const _medium = [0, 4, 1, 3];
  static const _wide = [0, 9, 1, 8, 4, 6, 2, 7, 3, 10];
  static const _shades = [2, 0, 3, 1, 2, 0, 0, 1, 2, 0, 1, 3, 1, 3, 0, 3, 0, 2];
  static const _mediumShades = [2, 0, 3, 0, 1, 2, 1, 3, 0];
  final _rng = math.Random();
  final _deck = <int>[];
  final _pending = <int>[];
  late final List<_Face> _faces;
  int _span = 0;
  bool _joining = false;
  Timer? _timer;
  int get _cols => widget.columns;
  // FlipGridWithSpans.GetEmptyCellCount (0x3ff): two grids of slots.
  // The shade belongs to the cell face, independently of the photo deck.
  int _next() {
    if (_deck.isEmpty) {
      _deck.addAll(
        [
          for (var i = 1; i < _names.length; i++) i,
          for (var i = _names.length - 1; i < _cols * 3 * 2; i++) -1,
        ]..shuffle(_rng),
      );
    }
    return _deck.removeLast();
  }

  @override
  void initState() {
    super.initState();
    final initial = _cols == 3 ? _mediumShades : _shades;
    _faces = List.generate(
      _cols * 3,
      (i) => (id: _next(), quadrant: -1, shade: initial[i]),
    );
    _pending.addAll(List.generate(_faces.length, (i) => i)..shuffle(_rng));
    _schedule();
  }

  void _schedule() {
    _timer = Timer(
      Duration(
        milliseconds: _joining && _pending.isNotEmpty
            ? 500
            : 200 + _rng.nextInt(1800),
      ),
      _advance,
    );
  }

  int _spanPhoto = 0;
  int _origin = 0;
  void _advance() {
    if (TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context)) {
      if (_pending.isEmpty) {
        _joining = !_joining;
        if (_joining) {
          final seq = _cols == 3 ? _medium : _wide;
          _origin = seq[_span++ % seq.length];
          _spanPhoto = _next();
          _pending.addAll(
            [_origin, _origin + 1, _origin + _cols, _origin + _cols + 1]
              ..shuffle(_rng),
          );
        } else {
          _pending.addAll(
            List.generate(_faces.length, (i) => i)..shuffle(_rng),
          );
        }
      }
      final index = _pending.removeLast();
      final delta = index - _origin;
      final q = _joining ? delta ~/ _cols * 2 + delta % _cols : -1;
      var photo = _joining ? _spanPhoto : _next();
      if (!_joining && photo >= 0 && photo == _faces[index].id) photo = _next();
      // FLIPGRID 0xdd0..0xe31: advance the previous seed by 1 or 2.
      final shade = (_faces[index].shade + 1 + _rng.nextInt(2)) % 3;
      setState(() => _faces[index] = (id: photo, quadrant: q, shade: shade));
    }
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Column(
        children: [
          for (var r = 0; r < 3; r++)
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var c = 0; c < _cols; c++)
                    Expanded(child: _Cell(face: _faces[r * _cols + c])),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Cell extends StatefulWidget {
  const _Cell({required this.face});
  final _Face face;
  @override
  State<_Cell> createState() => _CellState();
}

class _CellState extends State<_Cell> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
    value: 1,
  );
  late _Face _old = widget.face;
  @override
  void didUpdateWidget(_Cell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.face != oldWidget.face) {
      _old = oldWidget.face;
      _turn.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  Widget _picture(_Face face) {
    final m = StartTileMetrics.of(context);
    return ColoredBox(
      color: Color.lerp(m.background, _white, face.shade * .25)!,
      child: face.id < 0 ? null : _photo(face),
    );
  }

  Widget _photo(_Face face) {
    final q = face.quadrant;
    final photo = _Portrait(face.id);
    if (q < 0) return photo;
    return ClipRect(
      child: FractionallySizedBox(
        widthFactor: 2,
        heightFactor: 2,
        alignment: Alignment(q.isEven ? -1 : 1, q < 2 ? -1 : 1),
        child: photo,
      ),
    );
  }

  // FLIPGRID.UIX 13d8..14c9. The two faces use separate normalized
  // rotation tracks, crossing opacity at 0.120..0.121.
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _turn,
    builder: (context, child) {
      final t = _turn.value;
      // Keep the incoming face mounted and tightly sized at t == 1.
      // Only the rotating faces paint accent colors over the black surface.
      final alpha = ((t - .120) / .001).clamp(0.0, 1.0);
      Widget face(
        Widget image,
        double angle,
        double opacity, {
        bool incoming = false,
      }) => Opacity(
        key: ValueKey(incoming ? 'people-front' : 'people-outgoing'),
        opacity: opacity,
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, uixPerspective)
            ..rotateX(angle),
          child: image,
        ),
      );
      return Stack(
        fit: StackFit.expand,
        children: [
          if (alpha < 1)
            face(
              _picture(_old),
              math.pi *
                  .5 *
                  const UixLog(1.99).transform((t / .137).clamp(0, 1)),
              1 - alpha,
            ),
          face(
            child!,
            -math.pi * (1 - const UixLog(150).transform(t)),
            alpha,
            incoming: true,
          ),
        ],
      );
    },
    child: _picture(widget.face),
  );
}
