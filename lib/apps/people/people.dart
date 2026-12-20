import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:metro_ui/widgets/group_selector.dart';
import 'package:metro_ui/widgets/uix_popup.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:metro_ui/animations.dart';
import 'package:metro_ui/application_bar.dart';
import 'package:metro_ui/metro_page_push.dart';
import 'package:metro_ui/metro_theme_extensions.dart';
import 'package:metro_ui/page.dart';
import 'package:metro_ui/page_scaffold.dart';
import 'package:metro_ui/uix_metrics.dart';
import 'package:metro_ui/uix_typography.dart';
import 'package:metro_ui/widgets/button.dart';
import 'package:metro_ui/widgets/list_item.dart';
import 'package:metro_ui/widgets/page_header.dart';
import 'package:metro_ui/widgets/panorama.dart';
import 'package:metro_ui/widgets/pivot.dart';
import 'package:metro_ui/widgets/toggle_switch.dart';
import 'package:metro_ui/widgets/search_bar.dart';
import 'package:metro_ui/widgets/tile.dart';
import 'package:metro_ui/widgets/uix_edit_box.dart';
import 'package:metro_ui/widgets/uix_text.dart';
import 'package:windows_phone_simulator/app_registry.dart';
import 'package:windows_phone_simulator/start_menu.dart';

part 'people_tile.dart';
part 'recent.dart';
part 'people_pages.dart';
part 'people_groups.dart';

const _assets = 'images/wp8_people';
const _s = uixScale;
// Contactslist_ListStyle_AllListTitleMargins.left = -3 at 480x800.
const _allTitleOverhang = 3 * _s;

class _AllListClip extends CustomClipper<Rect> {
  const _AllListClip();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-_allTitleOverhang, 0, size.width, size.height);

  @override
  bool shouldReclip(_AllListClip oldClipper) => false;
}

const _white = Color(0xffffffff);
const _names = [
  'Alex Morgan',
  'Aaron Reed',
  'Alice Chen',
  'Ben Walker',
  'Bianca King',
  'Chris Miller',
  'Claire Bell',
  'Daniel Park',
  'Emily Ross',
  'Ethan Li',
  'Isha Shah',
  'James Wilson',
  'June Lin',
  'Lucas Hill',
  'Maya Brooks',
  'Noah Reyes',
];
const _posts = [
  (
    2,
    'The mountain was out for the whole ferry ride today.',
    '12 minutes ago',
    'Facebook',
    2,
  ),
  (
    3,
    'Does anyone have an extra ticket for the show at the Crocodile tonight?',
    '28 minutes ago',
    'Twitter',
    null,
  ),
  (
    10,
    'First day at the new studio. I can see the water from my desk!',
    '1 hour ago',
    'Facebook',
    5,
  ),
  (
    5,
    'Snow on the trail already. Bring warm socks tomorrow.',
    '2 hours ago',
    'Twitter',
    null,
  ),
  (
    12,
    'Coffee at the market before the first ferry.',
    'Yesterday',
    'Facebook',
    7,
  ),
];

class _Portrait extends StatelessWidget {
  const _Portrait(this.index);
  final int index;
  @override
  Widget build(BuildContext context) => ClipRect(
    child: FractionallySizedBox(
      widthFactor: 4,
      heightFactor: 4,
      alignment: Alignment((index % 4) * 2 / 3 - 1, (index ~/ 4) * 2 / 3 - 1),
      child: Image.asset(
        '$_assets/contacts.png',
        fit: BoxFit.fill,
        excludeFromSemantics: true,
      ),
    ),
  );
}

Widget _text(
  String text,
  double points, {
  Color? color,
  FontWeight weight = UixFontWeight.normal,
  int? lines,
}) => UixText(
  text,
  boundsType: UixTextBounds.tight,
  maxLines: lines,
  overflow: lines == null ? null : TextOverflow.ellipsis,
  style: TextStyle(
    fontSize: uixFontSize(points),
    fontWeight: weight,
    color: color,
  ),
);
Widget _gap(double height) => SizedBox(height: height * _s);
Color _accent(BuildContext context) =>
    MetroSystemThemeData.of(context).highContrast
    ? Theme.of(context).colorScheme.onSurface
    : Theme.of(context).colorScheme.primary;
AssetImage _editImage(BuildContext context) => AssetImage(
  "images/wp8_phone/editbox_${Theme.of(context).brightness == Brightness.light ? 'light' : 'dark'}.png",
);

class PeopleApp extends StatefulWidget {
  const PeopleApp({super.key});
  static void register() => AppRegistry().register(
    App(
      id: 'com.ms.people',
      name: 'People',
      icon: Image.asset('$startAssets/app_people.png', fit: BoxFit.contain),
      page: const PeopleApp(),
      supportsWide: true,
      tile: const LiveTile.custom(
        title: 'People',
        backgroundColor: Color(0x00000000),
        children: [PeopleTile()],
      ),
    ),
  );
  @override
  State<PeopleApp> createState() => _PeopleAppState();
}

enum _Pane { all, feeds, recent, together }

class _PeopleAppState extends State<PeopleApp> {
  final _key = GlobalKey<MetroPageScaffoldState>();
  final _query = TextEditingController();
  final _focus = FocusNode();
  final _contacts = [..._names];
  final _recent = [2, 3, 4, 5, 8, 14, 1, 9, 10, 7];
  final _room = _RoomData();
  final _groups = <String, List<int>>{
    'Family': [0, 2, 4, 8],
    'Friends': [3, 6, 10, 14],
    'Hiking': [1, 5, 11, 12],
  };
  _Pane _active = _Pane.all;
  bool _search = false;
  bool _lastName = false;
  int _feedOffset = 0;
  late final _pool = _RecentPool(_recent);
  String? _network;
  List<int> get _feed => [
    for (var i = 0; i < _posts.length; i++)
      if (_network == null || _posts[i].$4 == _network) i,
  ];
  Future<void> _filterFeed() async {
    final network = await _open<String>(
      MetroPageScaffold(
        header: const MetroPageHeader(
          title: Text('PEOPLE'),
          singlePivotHeader: Text('filter'),
        ),
        body: Builder(
          builder: (page) => ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24 * _s),
            children: [
              for (final item in ['all', 'Facebook', 'Twitter'])
                SingleLineListItem(
                  headerText: item,
                  onTap: () => Navigator.pop(page, item),
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted && network != null) {
      setState(() {
        _network = network == 'all' ? null : network;
        _feedOffset = 0;
      });
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _query.dispose();
    super.dispose();
  }

  Future<T?> _open<T>(Widget page) => metroPagePush<T>(
    context,
    MetroPageRoute<T>(builder: (_) => page),
    scaffoldKey: _key,
  );
  void _profile(int id) {
    _focus.unfocus();
    if (id != 0) {
      setState(() {
        _recent.remove(id);
        _recent.insert(0, id);
      });
    }
    _open<void>(_Profile(_contacts[id], id));
  }

  void _filter() {
    setState(() => _search = true);
    _focus.requestFocus();
  }

  Future<bool> _closeSearch() async {
    _focus.unfocus();
    _query.clear();
    setState(() => _search = false);
    return false;
  }

  Future<void> _new() async {
    final group = _active == _Pane.together;
    final result = await _open<String>(_NameEditor(group: group));
    if (!mounted || result == null) return;
    setState(() {
      if (group) {
        _groups.putIfAbsent(result, () => []);
      } else {
        _contacts.add(result);
      }
    });
  }

  Future<void> _settings() async {
    final sort = await _open<bool>(_SortPage(lastName: _lastName));
    if (mounted && sort != null) setState(() => _lastName = sort);
  }

  MetroAppBarButton _command(String label, VoidCallback onPressed) =>
      MetroAppBarButton(
        label: label,
        icon: Image.asset('$_assets/$label.png', excludeFromSemantics: true),
        onPressed: onPressed,
      );
  // ContactsHub 0xadd..0xbb6 selects the command set by pane.
  MetroApplicationBar get _bar => MetroApplicationBar(
    buttons: [
      if (_active == _Pane.all || _active == _Pane.together)
        _command('new', _new),
      if (_active == _Pane.all) _command('search', _filter),
      if (_active == _Pane.feeds)
        _command(
          'refresh',
          () => setState(() => _feedOffset = (_feedOffset + 1) % _feed.length),
        ),
    ],
    menuItems: [MetroAppBarMenuItem(label: 'settings', onPressed: _settings)],
  );

  @override
  Widget build(BuildContext context) => MetroPageScaffold(
    key: _key,
    extendBodyToApplicationBar: false,
    backButtonVisibility: _search
        ? MetroBackButtonVisibility.show
        : MetroBackButtonVisibility.auto,
    onWillPop: _search ? _closeSearch : null,
    applicationBar: _search ? null : _bar,
    body: Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: _search,
          child: MetroPanorama(
            title: const Text('People'),
            onPageChange: (i) => setState(() => _active = _Pane.values[i]),
            items: [
              for (final pane in _Pane.values)
                MetroPanoramaItem.custom(child: _pane(pane)),
            ],
          ),
        ),
        if (_search)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24 * _s),
              child: Column(
                children: [
                  _gap(95),
                  MetroSearchBar(
                    controller: _query,
                    focusNode: _focus,
                    backgroundImage: _editImage(context),
                    onChanged: (_) => setState(() {}),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.only(top: 19 * _s),
                      children: _rows(filtering: true),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
  // Each custom pane owns its label and scroll position. ContactsHub 0xd31..0xddc.
  Widget _pane(_Pane pane) {
    final feed = _feed;
    final all = pane == _Pane.all;
    final title = switch (pane) {
      _Pane.all => 'all',
      _Pane.feeds => "what's new",
      _Pane.recent => 'recent',
      _Pane.together => 'together',
    };
    final list = ListView(
      primary: false,
      clipBehavior: all ? Clip.none : Clip.hardEdge,
      key: PageStorageKey(pane),
      padding: EdgeInsets.only(
        right: all ? 20 * _s : 0,
        top: pane == _Pane.feeds ? 10 * _s : 0,
        bottom: 36 * _s,
      ),
      children: [
        if (!all) _gap(18),
        Transform.translate(
          offset: Offset(all ? -_allTitleOverhang : 0, 0),
          child: _text(title, 50, weight: UixFontWeight.semiLight, lines: 1),
        ),
        if (!all) _gap(46),
        ...switch (pane) {
          _Pane.all => [_gap(20), _me(), _gap(9), ..._rows()],
          _Pane.feeds => [
            _gap(9),
            Tile(
              onTap: _filterFeed,
              child: _text(
                _network ?? 'all',
                17,
                color: _accent(context),
                weight: UixFontWeight.semiBold,
              ),
            ),
            _gap(26),
            for (var i = 0; i < feed.length; i++)
              _post(feed[(i + _feedOffset) % feed.length]),
          ],
          _Pane.recent => [
            _gap(19),
            Wrap(
              spacing: 12 * _s,
              runSpacing: 12 * _s,
              children: [for (final id in _recent) _recentTile(id)],
            ),
          ],
          _Pane.together => _together(),
        },
      ],
    );
    // Preserve vertical clipping while admitting the title's negative margin.
    return all ? ClipRect(clipper: const _AllListClip(), child: list) : list;
  }

  Widget _me() => Tile(
    onTap: () => _profile(0),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox.square(dimension: 173 * _s, child: _Portrait(0)),
        const SizedBox(width: 12 * _s),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _text(
                _contacts.first,
                20,
                color: _accent(context),
                weight: UixFontWeight.semiBold,
              ),
              _gap(12),
              _text(
                'Heading out for a walk by the lake.',
                20,
                weight: UixFontWeight.semiLight,
              ),
            ],
          ),
        ),
      ],
    ),
  );
  String _sort(int i) =>
      _lastName ? _contacts[i].split(' ').last : _contacts[i];
  Future<void> _jump(
    BuildContext anchor,
    String current,
    Map<String, int> rows,
  ) async {
    final position = Scrollable.of(anchor).position;
    final box = anchor.findRenderObject()!;
    final origin = RenderAbstractViewport.of(box)
        .getOffsetToReveal(box, 0)
        .offset;
    final theme = Theme.of(context);
    final selected = await Navigator.push(
      context,
      UixPopupRoute<String>(
        brightness: theme.brightness,
        useSafeArea: true,
        pageBuilder: (page, _, _) => Theme(
          data: theme,
          child: DefaultTextStyle(
            style: theme.textTheme.bodyMedium!,
            child: GroupSelector(
              labels: {
                '#',
                ...'abcdefghijklmnopqrstuvwxyz'.split(''),
                ...rows.keys,
              }.toList(),
              available: rows.keys.toSet(),
              onSelected: (letter) => Navigator.pop(page, letter),
            ),
          ),
        ),
      ),
    );
    if (!anchor.mounted || selected == null) return;
    // Both letter headers and contact rows use a 74-unit pitch.
    final target = origin + (rows[selected]! - rows[current]!) * 74 * _s;
    position.jumpTo(
      target.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
  }

  List<Widget> _rows({bool filtering = false}) {
    final q = filtering ? _query.text.trim().toLowerCase() : '';
    final ids = [
      for (int i = 1; i < _contacts.length; i++)
        if (_contacts[i].toLowerCase().contains(q)) i,
    ]..sort((a, b) => _sort(a).toLowerCase().compareTo(_sort(b).toLowerCase()));
    if (ids.isEmpty) return [_text('No results', 20)];
    final rows = <String, int>{};
    String? initial;
    final result = <Widget>[];
    for (final id in ids) {
      final letter = _sort(id).characters.first.toLowerCase();
      if (!filtering && letter != initial) {
        initial = letter;
        rows[letter] = result.length;
        result.add(
          Builder(
            builder: (anchor) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 6 * _s),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Tile(
                  onTap: () => _jump(anchor, letter, rows),
                  child: SizedBox.square(
                    dimension: 62 * _s,
                    child: ColoredBox(
                      color: Theme.of(context).colorScheme.primary,
                      child: Padding(
                        padding: const EdgeInsets.only(
                          left: 7 * _s,
                          right: 11 * _s,
                          bottom: 13 * _s,
                        ),
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: _text(
                            letter,
                            36,
                            color: _white,
                            weight: UixFontWeight.semiLight,
                            lines: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }
      result.add(_contact(id, () => _profile(id)));
    }
    return result;
  }

  Widget _contact(int id, VoidCallback action) => Tile(
    onTap: action,
    child: SizedBox(
      height: 74 * _s,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6 * _s, right: 17 * _s),
            child: SizedBox.square(dimension: 62 * _s, child: _photo(id)),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 22 * _s, right: 36 * _s),
              child: _text(
                _contacts[id],
                24,
                weight: UixFontWeight.semiLight,
                lines: 1,
              ),
            ),
          ),
        ],
      ),
    ),
  );
  Widget _recentTile(int id) => _RecentTile(
    key: ValueKey(id),
    id: id,
    name: _contacts[id],
    active: _active == _Pane.recent,
    pool: _pool,
    onTap: () => _profile(id),
  );
  Widget _post(int index) => _feedPost(context, index, _contacts, _profile);
  List<Widget> _together() => [
    _gap(17),
    _text('Rooms', 22),
    _gap(30),
    Align(
      alignment: Alignment.centerLeft,
      child: _group('Family Room', _room.members, room: true),
    ),
    _gap(58),
    _text('Groups', 22),
    _gap(30),
    Wrap(
      spacing: 12 * _s,
      runSpacing: 12 * _s,
      children: [
        for (final entry in _groups.entries) _group(entry.key, entry.value),
      ],
    ),
  ];
  Widget _group(String name, List<int> members, {bool room = false}) => Tile(
    onTap: () async {
      await _open<void>(
        _GroupLanding(
          name: name,
          contacts: _contacts,
          members: members,
          roomData: room ? _room : null,
        ),
      );
      if (mounted) setState(() {});
    },
    child: SizedBox(
      width: (room ? 358 : 173) * _s,
      height: 173 * _s,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: Theme.of(context).colorScheme.primary),
          if (room)
            Image.asset('$_assets/room.jpg', fit: BoxFit.cover)
          else if (members.isNotEmpty)
            Column(
              children: [
                for (var r = 0; r < 2; r++)
                  Expanded(
                    child: Row(
                      children: [
                        for (var c = 0; c < 2; c++)
                          Expanded(
                            child: r * 2 + c < members.length
                                ? _photo(members[r * 2 + c])
                                : const SizedBox.expand(),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ColoredBox(
              color: const Color(0x99000000),
              child: Padding(
                padding: const EdgeInsets.all(10 * _s),
                child: _text(name, 15, color: _white, lines: 1),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _photo(int id) => id < _names.length
    ? _Portrait(id)
    : Image.asset('$startAssets/app_people.png', fit: BoxFit.cover);

Widget _feedPost(
  BuildContext context,
  int index,
  List<String> contacts,
  ValueChanged<int> profile,
) {
  final (id, message, time, network, image) = _posts[index];
  return Padding(
    padding: const EdgeInsets.only(bottom: 46 * _s, right: 20 * _s),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Tile(
          onTap: () => profile(id),
          child: Row(
            children: [
              SizedBox.square(dimension: 99 * _s, child: _Portrait(id)),
              const SizedBox(width: 12 * _s),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _text(
                      contacts[id],
                      22,
                      color: _accent(context),
                      weight: UixFontWeight.semiBold,
                    ),
                    _gap(8),
                    _text(network, 15),
                  ],
                ),
              ),
            ],
          ),
        ),
        _gap(16),
        _text(message, 20, weight: UixFontWeight.semiLight),
        if (image != null) ...[
          _gap(12),
          Image.asset(
            '$startAssets/sample_photo_tile_0$image.jpg',
            width: 358 * _s,
            fit: BoxFit.cover,
          ),
        ],
        _gap(14),
        _text(time, 15, color: _accent(context)),
      ],
    ),
  );
}
