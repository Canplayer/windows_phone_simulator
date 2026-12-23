import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:metro_ui/animations.dart';
import 'package:metro_ui/application_bar.dart';
import 'package:metro_ui/metro_page_push.dart';
import 'package:metro_ui/page.dart';
import 'package:metro_ui/widgets/photo_viewer.dart';
import 'package:metro_ui/widgets/photo_grid.dart';
import 'package:metro_ui/page_scaffold.dart';
import 'package:metro_ui/uix_metrics.dart';
import 'package:metro_ui/uix_typography.dart';
import 'package:metro_ui/widgets/context_menu.dart';
import 'package:metro_ui/widgets/list_item.dart';
import 'package:metro_ui/widgets/message_box.dart';
import 'package:metro_ui/widgets/page_header.dart';
import 'package:metro_ui/widgets/panorama.dart';
import 'package:metro_ui/widgets/pivot.dart';
import 'package:metro_ui/widgets/tile.dart';
import 'package:metro_ui/widgets/uix_page_slide.dart';
import 'package:metro_ui/widgets/uix_popup.dart';
import 'package:metro_ui/widgets/uix_text.dart';
import 'package:windows_phone_simulator/app_registry.dart';
import 'package:windows_phone_simulator/start_menu.dart';

part 'gallery.dart';
part 'viewer.dart';

const _assets = 'images/wp8_photos';
const _s = uixScale;
const _white = Color(0xffffffff);
const _black = Color(0xff000000);
const _clear = Color(0x00000000);
const _albumNames = ['Camera Roll', 'Saved Pictures', 'Screenshots'];
const _people = ['Alice Chen', 'Ben Walker', 'Emily Ross'];
const _dates = ['december 2012', 'november 2012', 'october 2012'];
const _pivotNames = ['albums', 'date', 'favorites', 'people'];

AssetImage _image(int id) => AssetImage('$_assets/sample_photo_0$id.jpg');
AssetImage _tileImage(int id) =>
    AssetImage('$startAssets/sample_photo_tile_0$id.jpg');
Widget _label(
  String text,
  double size, {
  Color? color,
  FontWeight weight = UixFontWeight.semiLight,
  int? lines,
}) => UixText(
  text,
  boundsType: UixTextBounds.tight,
  maxLines: lines,
  overflow: lines == null ? null : TextOverflow.ellipsis,
  style: TextStyle(
    color: color,
    fontSize: uixFontSize(size),
    fontWeight: weight,
  ),
);
Widget _gap(double value) => SizedBox(height: value * _s);
MetroAppBarButton _button(String icon, String label, VoidCallback? action) =>
    MetroAppBarButton(
      label: label,
      icon: Image.asset('$_assets/$icon.png', excludeFromSemantics: true),
      onPressed: action,
    );
MetroAppBarMenuItem _menu(String label, VoidCallback action) =>
    MetroAppBarMenuItem(label: label, onPressed: action);

// One in-memory collection per registered app. IDs remain stable when items
// are deleted or re-ordered. No device photos or accounts are accessed.
class _Library extends ChangeNotifier {
  final ids = List.generate(9, (i) => i);
  final favorites = <int>{0, 1, 2, 3, 4, 5, 6, 7, 8};
  int? background = 0;
  bool shuffle = false;
  int lastPane = 0;
  final _random = math.Random();
  List<int> album(int index) => ids
      .where(
        (i) =>
            (i < 5
                ? 0
                : i < 8
                ? 1
                : 2) ==
            index,
      )
      .toList();
  List<int> person(int index) => ids.where((i) => i % 3 == index).toList();
  List<int> get starred => ids.where(favorites.contains).toList();
  List<int> get cycle {
    if (!shuffle && background != null && _manual) return [background!];
    return favorites.isEmpty ? ids : starred;
  }

  bool _manual = false;
  void choose(int id) {
    background = id;
    shuffle = false;
    _manual = true;
    notifyListeners();
  }

  void randomize() {
    _manual = false;
    shuffle = true;
    final choices = cycle.where((i) => i != background).toList();
    if (choices.isNotEmpty) {
      background = choices[_random.nextInt(choices.length)];
    }
    notifyListeners();
  }

  void star(Iterable<int> items, bool value) {
    if (value) {
      favorites.addAll(items);
    } else {
      favorites.removeAll(items);
    }
    notifyListeners();
  }

  void remove(Set<int> items) {
    ids.removeWhere(items.contains);
    favorites.removeAll(items);
    if (items.contains(background)) {
      background = ids.firstOrNull;
      _manual = false;
    }
    notifyListeners();
  }
}

class PhotosApp extends StatefulWidget {
  PhotosApp({super.key}) : _library = _Library();
  final _Library _library;
  static void register() {
    final page = PhotosApp();
    final data = page._library;
    AppRegistry().register(
      App(
        id: 'com.ms.photo',
        name: 'Photos',
        supportsWide: true,
        icon: Image.asset('$startAssets/app_photos.png', fit: BoxFit.contain),
        page: page,
        // Windows/System32/Manifests/Photos.xml: PrimaryToken/TemplateCycle.
        tile: ListenableBuilder(
          listenable: data,
          builder: (_, _) => LiveTile.cycle(
            title: 'Photos',
            smallBackgroundImage: const AssetImage(
              '$startAssets/photos_small.png',
            ),
            images: [for (final id in data.cycle) _tileImage(id)],
          ),
        ),
      ),
    );
  }

  @override
  State<PhotosApp> createState() => _PhotosAppState();
}

mixin _Navigation<T extends StatefulWidget> on State<T> {
  final scaffold = GlobalKey<MetroPageScaffoldState>();
  Future<R?> open<R>(Widget page) => metroPagePush<R>(
    context,
    MetroPageRoute<R>(builder: (_) => page),
    scaffoldKey: scaffold,
  );
}

class _PhotosAppState extends State<PhotosApp> with _Navigation {
  _Library get data => widget._library;
  int _refresh = 0;
  late final int _first;
  late int _active;
  @override
  void initState() {
    super.initState();
    _first = _active = data.lastPane;
    if (data.shuffle) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && data.shuffle) data.randomize();
      });
    }
  }

  void _gallery(int index) => open<void>(_Gallery(data, initial: index));
  void _cameraRoll() => open<void>(_Gallery(data, album: 0));
  Future<void> _choose() async {
    final id = await open<int>(_Gallery(data, picking: true));
    if (mounted && id != null) data.choose(id);
  }

  Widget _link(String text, VoidCallback tap) => Tile(
    onTap: tap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 16 * _s),
      child: _label(text, 32, color: _white),
    ),
  );
  // TimesSquareLinks: the standard body begins at 318, panel margin -16.
  Widget _links() => ListView(
    primary: false,
    padding: const EdgeInsets.only(top: (318 - 198 - 16) * _s, bottom: 54 * _s),
    children: [
      _link('Camera Roll', _cameraRoll),
      _link('albums', () => _gallery(0)),
      _link('date', () => _gallery(1)),
      _link('people', () => _gallery(3)),
    ],
  );
  Widget _pane(String header, List<Widget> children) => ListView(
    primary: false,
    key: PageStorageKey(header),
    padding: const EdgeInsets.only(top: 18 * _s, bottom: 60 * _s),
    children: [
      _label(header, 50, color: _white, lines: 1),
      _gap(46),
      ...children,
    ],
  );
  Widget _favorites() => _pane('favorites', [
    if (data.favorites.isEmpty)
      _label(
        'Add photos to your favorites to see them here.',
        20,
        color: _white,
      )
    else ...[
      MetroPhotoGrid.favorites(
        children: [
          for (final id in data.starred)
            _PhotoCell(
              data,
              id,
              onTap: () => open<void>(_Viewer(data, data.starred, id)),
              key: ValueKey('wall-$id'),
            ),
        ],
      ),
      _gap(32),
      _link('see all', () => _gallery(2)),
    ],
  ]);
  Widget _updates() {
    final ids = data.ids.reversed.take(3).toList();
    return _pane("what's new", [
      for (var i = 0; i < ids.length; i++) ...[
        _label(
          _people[(i + _refresh) % 3],
          22,
          weight: UixFontWeight.semiBold,
          color: _white,
        ),
        _gap(6),
        _label(
          ['12 minutes ago', '2 hours ago', 'Yesterday'][i],
          15,
          color: _white,
        ),
        _gap(14),
        Align(
          alignment: Alignment.centerLeft,
          child: Tile(
            onTap: () => open<void>(_Viewer(data, ids, ids[i])),
            child: Image(
              image: _image(ids[i]),
              width: 358 * _s,
              fit: BoxFit.cover,
            ),
          ),
        ),
        _gap(38),
      ],
    ]);
  }

  Widget _apps() => _pane('apps', [
    // A local photo extension so the conditional extras pane has a target.
    Tile(
      onTap: () => open<void>(_Gallery(data, initial: 2)),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 62 * _s,
            child: ColoredBox(
              color: Theme.of(context).colorScheme.primary,
              child: Image.asset('$startAssets/app_photos.png'),
            ),
          ),
          const SizedBox(width: 17 * _s),
          Expanded(child: _label('Favorites', 24, color: _white)),
        ],
      ),
    ),
  ]);
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: data,
    builder: (context, _) {
      final panes = [_links(), _favorites(), _updates(), _apps()];
      final background = data.background;
      return MetroPageScaffold(
        key: scaffold,
        backgroundColor: _black,
        applicationBar: MetroApplicationBar(
          mini: true,
          buttonColor: _white,
          backgroundColor: const Color(0x99000000),
          menuItems: [
            _menu('choose background', _choose),
            _menu('shuffle background', data.randomize),
            if (_active == 2)
              _menu('refresh', () => setState(() => _refresh++)),
            _menu('settings', () => open<void>(_PhotoSettings(data))),
          ],
        ),
        body: MetroPanorama(
          title: const Text('photos'),
          titleStyle: const TextStyle(color: _white),
          background: SizedBox(
            width: 1100 * _s,
            child: Opacity(
              opacity: .8,
              child: AnimatedSwitcher(
                duration: const Duration(seconds: 1),
                switchInCurve: const UixLog(150),
                switchOutCurve: const UixLog(150),
                layoutBuilder: (current, previous) => Stack(
                  fit: StackFit.expand,
                  children: [...previous, ?current],
                ),
                child: background == null
                    ? const ColoredBox(color: _black)
                    : Image(
                        key: ValueKey(background),
                        image: _image(background),
                        fit: BoxFit.cover,
                      ),
              ),
            ),
          ),
          onPageChange: (i) => setState(() {
            _active = (_first + i) % panes.length;
            data.lastPane = _active == 3 ? 0 : _active;
          }),
          items: [
            for (var i = 0; i < panes.length; i++)
              MetroPanoramaItem.custom(
                child: panes[(_first + i) % panes.length],
              ),
          ],
        ),
      );
    },
  );
}

class _PhotoSettings extends StatelessWidget {
  const _PhotoSettings(this.data);
  final _Library data;
  @override
  Widget build(BuildContext context) => MetroPageScaffold(
    header: const MetroPageHeader(
      title: Text('SETTINGS'),
      singlePivotHeader: Text('photos+camera'),
    ),
    body: ListenableBuilder(
      listenable: data,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24 * _s),
        children: [
          DoubleLineListItem(
            headerText: 'shuffle background',
            subHeaderText: data.shuffle ? 'On' : 'Off',
            onTap: () {
              if (!data.shuffle) {
                data.randomize();
              } else if (data.background != null) {
                data.choose(data.background!);
              }
            },
          ),
        ],
      ),
    ),
  );
}
