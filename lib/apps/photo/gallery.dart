part of 'photos.dart';

Future<bool> _delete(BuildContext context, _Library data, Set<int> ids) async {
  final ok = await MetroMessageBox(
    title: ids.length == 1 ? 'Delete photo?' : 'Delete photos?',
    message: ids.length == 1
        ? 'This photo will be deleted.'
        : 'These photos will be deleted.',
    confirmLabel: 'delete',
    cancelLabel: 'cancel',
  ).show(context);
  if (ok != true) return false;
  data.remove(ids);
  return true;
}

class _PhotoCell extends StatelessWidget {
  const _PhotoCell(
    this.data,
    this.id, {
    super.key,
    required this.onTap,
    this.selecting = false,
    this.selected = false,
    this.menu = true,
  });
  final _Library data;
  final int id;
  final VoidCallback onTap;
  final bool selecting, selected, menu;
  @override
  Widget build(BuildContext context) {
    final child = MetroPhotoTile(
      image: _image(id),
      onTap: onTap,
      selecting: selecting,
      selected: selected,
    );
    if (selecting || !menu) return child;
    final star = data.favorites.contains(id);
    return MetroContextMenu(
      menu: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MetroContextMenuItem(
            onTap: () => data.star([id], !star),
            child: Text(star ? 'remove from favorites' : 'add to favorites'),
          ),
          MetroContextMenuItem(
            onTap: () => _delete(context, data, {id}),
            child: const Text('delete'),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _Gallery extends StatefulWidget {
  const _Gallery(
    this.data, {
    this.initial = 0,
    this.album,
    this.person,
    this.picking = false,
  });
  final _Library data;
  final int initial;
  final int? album, person;
  final bool picking;
  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> with _Navigation {
  _Library get data => widget.data;
  late int _index = widget.initial;
  final _selected = <int>{};
  bool _selecting = false;
  bool get _single => widget.album != null || widget.person != null;
  List<int> _items(int index) {
    if (widget.album case final int i) return data.album(i);
    if (widget.person case final int i) return data.person(i);
    return index == 2 ? data.starred : data.ids.toList();
  }

  void _toggleSelect() {
    setState(() {
      _selecting = !_selecting;
      _selected.clear();
    });
  }

  Future<void> _enter({int? album, int? person}) async {
    final result = await open<int>(
      _Gallery(data, album: album, person: person, picking: widget.picking),
    );
    if (mounted && widget.picking && result != null) {
      Navigator.pop(context, result);
    }
  }

  void _tap(List<int> ids, int id) {
    if (widget.picking) {
      Navigator.pop(context, id);
      return;
    }
    if (_selecting) {
      setState(() {
        if (!_selected.remove(id)) _selected.add(id);
      });
      return;
    }
    open<void>(_Viewer(data, ids, id));
  }

  MetroApplicationBar? get _bar {
    if (widget.picking || (!_single && (_index == 0 || _index == 3))) {
      return null;
    }
    if (!_selecting) {
      return MetroApplicationBar(
        buttons: [_button('select', 'select', _toggleSelect)],
      );
    }
    final all = _items(_index);
    final full = all.length == _selected.length;
    return MetroApplicationBar(
      buttons: [
        if (_single || _index != 2) ...[
          _button(
            'favorite',
            'favorite',
            _selected.isEmpty
                ? null
                : () {
                    data.star(_selected, true);
                    _toggleSelect();
                  },
          ),
          _button(
            'delete',
            'delete',
            _selected.isEmpty
                ? null
                : () async {
                    if (await _delete(context, data, {..._selected}) &&
                        mounted) {
                      _toggleSelect();
                    }
                  },
          ),
        ],
        _button(
          'share',
          'share',
          _selected.isEmpty
              ? null
              : () => open<void>(_Share(_selected.toList())),
        ),
      ],
      menuItems: [
        _menu(
          full ? 'unselect all' : 'select all',
          () => setState(() {
            if (full) {
              _selected.clear();
            } else {
              _selected.addAll(all);
            }
          }),
        ),
      ],
    );
  }

  Widget _cover(String label, List<int> ids, VoidCallback tap) => Tile(
    onTap: tap,
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (ids.isEmpty)
          Image.asset('$_assets/empty.png', fit: BoxFit.cover)
        else
          Image(image: _image(ids.first), fit: BoxFit.cover),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_clear, Color(0xbb000000)],
              stops: [.58, 1],
            ),
          ),
        ),
        Positioned(
          bottom: 12 * _s,
          left: 12 * _s,
          right: 4 * _s,
          child: _label(
            label,
            15,
            weight: UixFontWeight.semiBold,
            color: _white,
            lines: 1,
          ),
        ),
      ],
    ),
  );
  Widget _grid(List<int> ids, Iterable<int> subset) => MetroPhotoGrid(
    children: [
      for (final id in subset)
        _PhotoCell(
          data,
          id,
          key: ValueKey('photo-$id'),
          onTap: () => _tap(ids, id),
          selecting: _selecting,
          selected: _selected.contains(id),
          menu: !widget.picking,
        ),
    ],
  );
  // Gallery 0x37a4..0x3827 creates one selector option per month;
  // 0x3a25..0x3a3d enables grouping and sticky group headers.
  Widget _byDate(List<int> ids) {
    final theme = Theme.of(context);
    final months = [
      for (var i = 0; i < _dates.length; i++)
        if (ids.any((id) => id ~/ 3 == i)) i,
    ];
    final anchors = {for (final month in months) month: GlobalKey()};
    Future<void> choose() async {
      final selected = await Navigator.push(
        context,
        UixPopupRoute<int>(
          brightness: theme.brightness,
          useSafeArea: true,
          pageBuilder: (page, _, _) => Theme(
            data: theme,
            child: DefaultTextStyle(
              style: theme.textTheme.bodyMedium!,
              child: ListView(
                padding: const EdgeInsets.all(24 * _s),
                children: [
                  for (final month in months)
                    SingleLineListItem(
                      headerText: _dates[month],
                      onTap: () => Navigator.pop(page, month),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      if (!mounted || selected == null) return;
      final anchor = anchors[selected]?.currentContext;
      if (anchor != null && anchor.mounted) {
        await Scrollable.ensureVisible(anchor);
      }
    }

    return CustomScrollView(
      primary: false,
      key: const PageStorageKey('photo-months'),
      slivers: [
        for (final month in months)
          SliverMainAxisGroup(
            slivers: [
              PinnedHeaderSliver(
                child: ColoredBox(
                  key: anchors[month],
                  color: theme.scaffoldBackgroundColor,
                  child: Tile(
                    onTap: choose,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        12 * _s,
                        60 * _s,
                        12 * _s,
                        40 * _s,
                      ),
                      child: _label(
                        _dates[month],
                        24,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(right: 24 * _s),
                  child: _grid(ids, ids.where((id) => id ~/ 3 == month)),
                ),
              ),
            ],
          ),
        SliverToBoxAdapter(child: _gap(95)),
      ],
    );
  }

  Widget _page(int index) {
    final ids = _items(index);
    if (!_single && index == 1 && ids.isNotEmpty) return _byDate(ids);
    return ListView(
      primary: false,
      key: PageStorageKey(index),
      padding: const EdgeInsets.only(right: 24 * _s, bottom: 95 * _s),
      children: [
        if (!_single && (index == 0 || index == 3))
          MetroPhotoGrid.albums(
            children: [
              if (index == 0)
                for (var i = 0; i < _albumNames.length; i++)
                  _cover(_albumNames[i], data.album(i), () => _enter(album: i))
              else
                for (var i = 0; i < _people.length; i++)
                  _cover(_people[i], data.person(i), () => _enter(person: i)),
            ],
          )
        else if (ids.isEmpty)
          _label(
            index == 2 ? 'No favorites yet.' : "Looks like this album's empty.",
            20,
          )
        else
          _grid(ids, ids),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: data,
    builder: (context, _) {
      final title = widget.picking ? 'CHOOSE A PHOTO' : 'PHOTOS';
      return MetroPageScaffold(
        key: scaffold,
        applicationBar: _bar,
        onWillPop: _selecting
            ? () async {
                _toggleSelect();
                return false;
              }
            : null,
        header: MetroPageHeader(
          title: Text(_selecting ? '${_selected.length} selected' : title),
          minimumPadding: const EdgeInsets.only(left: 24 * _s, top: 22 * _s),
          titleGap: 22 * _s,
          singlePivotHeader: _single
              ? Text(
                  widget.person != null
                      ? _people[widget.person!]
                      : _albumNames[widget.album!],
                )
              : null,
          singlePivotHeaderBottomGap: 55 * _s,
        ),
        body: _single
            ? Padding(
                padding: const EdgeInsets.only(left: 24 * _s),
                child: _page(0),
              )
            : Pivot(
                initialPage: widget.initial,
                interactive: !_selecting,
                onPageChanged: (_, i) => setState(() => _index = i),
                items: [
                  for (var i = 0; i < 4; i++)
                    PivotItem(title: Text(_pivotNames[i]), page: _page(i)),
                ],
              ),
      );
    },
  );
}

// Local preview only. No account, external intent or network upload.
class _Share extends StatelessWidget {
  const _Share(this.ids);
  final List<int> ids;
  @override
  Widget build(BuildContext context) => MetroPageScaffold(
    header: const MetroPageHeader(
      title: Text('PHOTOS'),
      singlePivotHeader: Text('share'),
    ),
    body: ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24 * _s),
      children: [
        MetroPhotoGrid(
          children: [
            for (final id in ids) Image(image: _image(id), fit: BoxFit.cover),
          ],
        ),
        _gap(28),
        _label('No accounts configured.', 20),
      ],
    ),
  );
}
