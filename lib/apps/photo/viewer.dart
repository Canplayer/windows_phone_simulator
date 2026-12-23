part of 'photos.dart';

// PhotoEntLib!SPVHelpers SharedPinchStretchState and SPVScroller.
class _Viewer extends StatefulWidget {
  const _Viewer(this.data, this.ids, this.start);
  final _Library data;
  final List<int> ids;
  final int start;
  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> with _Navigation {
  final _slide = GlobalKey<UixPageSlideState>();
  GlobalKey<MetroPhotoViewerState> _viewer = GlobalKey();
  late final List<int> _ids = List.of(widget.ids);
  late int _index = _ids.indexOf(widget.start);
  int get _id => _ids[_index];
  _Library get data => widget.data;
  final _rotation = <int, int>{};
  bool _showBar = true, _strip = false;
  Future<void> _remove() async {
    final id = _id;
    if (!await _delete(context, data, {id}) || !mounted) return;
    if (_ids.length == 1) {
      Navigator.pop(context);
      return;
    }

    setState(() {
      _ids.remove(id);
      _index = math.min(_index, _ids.length - 1);
      _viewer = GlobalKey();
      _strip = false;
    });
  }

  MetroApplicationBar get _bar {
    final star = data.favorites.contains(_id);
    return MetroApplicationBar(
      mini: true,
      backgroundColor: _clear,
      buttonColor: _white,
      menuItems: [
        _menu('share...', () => open<void>(_Share([_id]))),
        _menu(star ? 'remove from favorites' : 'add to favorites', () {
          data.star([_id], !star);
          setState(() {});
        }),
        _menu('use as background', () => data.choose(_id)),
        _menu(
          'rotate',
          () => setState(() {
            _rotation[_id] = ((_rotation[_id] ?? 0) + 1) % 4;
            _viewer = GlobalKey();
          }),
        ),
        _menu('delete', _remove),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => MetroPageScaffold(
    key: scaffold,
    backgroundColor: _black,
    disableDefaultPushAnimation: true,
    disableDefaultPopAnimation: true,
    onDidPush: () async {
      await _slide.currentState?.show();
    },
    onDidPop: () async {
      await _slide.currentState?.hide();
    },
    onWillPop: () async => !(_viewer.currentState?.restoreFit() ?? false),
    applicationBar: _showBar && !_strip ? _bar : null,
    body: UixPageSlide(
      key: _slide,
      initiallyVisible: false,
      child: KeyedSubtree(
        key: const ValueKey('spv'),
        child: MetroPhotoViewer(
          key: _viewer,
          itemCount: _ids.length,
          initialIndex: _index,
          onChanged: (i) => setState(() => _index = i),
          onFilmstripChanged: (strip) => setState(() => _strip = strip),
          onTap: () => setState(() => _showBar = !_showBar),
          onLongPress: () {
            if (!_showBar) setState(() => _showBar = true);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) MetroAppBarScope.controllerOf(context)?.openMenu();
            });
            WidgetsBinding.instance.scheduleFrame();
          },
          itemSize: (i) => (_rotation[_ids[i]] ?? 0).isEven
              ? const Size(1024, 768)
              : const Size(768, 1024),
          itemBuilder: (_, i) => RotatedBox(
            key: ValueKey('spv-${_ids[i]}'),
            quarterTurns: _rotation[_ids[i]] ?? 0,
            child: Image(image: _image(_ids[i]), fit: BoxFit.contain),
          ),
        ),
      ),
    ),
  );
}
