part of 'people.dart';

// ContactsApp!GroupCard and RoomsApp!RoomCard share MemberTile, but use
// different navigation containers. Only the room has a local conversation.
class _RoomData {
  final members = [0, 2, 4, 8];
  final chat = <(int, String)>[
    (2, "Are we still on for Sunday?"),
    (0, "Yes! Meet at the ferry at ten."),
    (4, "I’ll bring sandwiches."),
  ];
  final notes = [
    ('Sunday picnic', 'Ferry at 10:00\nSandwiches, apples and a blanket.'),
    ('Shopping list', 'Coffee\nMilk\nBread\nApples'),
  ];
}

class _GroupLanding extends StatefulWidget {
  const _GroupLanding({
    required this.name,
    required this.members,
    required this.contacts,
    this.roomData,
  });
  final String name;
  final List<int> members;
  final List<String> contacts;
  final _RoomData? roomData;
  @override
  State<_GroupLanding> createState() => _GroupLandingState();
}

class _GroupLandingState extends State<_GroupLanding> {
  final _key = GlobalKey<MetroPageScaffoldState>();
  int _pane = 0;
  bool get room => widget.roomData != null;
  final _events = [
    ('10:00 AM', 'Family picnic', 'Ferry terminal'),
    ('4:30 PM', 'Dinner at home', 'Bring the photos from last week.'),
  ];
  final _photos = [2, 5, 7, 0, 1, 3, 4, 6];

  Future<T?> _open<T>(Widget page) => metroPagePush<T>(
    context,
    MetroPageRoute<T>(builder: (_) => page),
    scaffoldKey: _key,
  );
  void _profile(int id) => _open<void>(_Profile(widget.contacts[id], id));
  void _detail(String title, String text) => _open<void>(
    MetroPageScaffold(
      header: MetroPageHeader(
        title: Text(widget.name),
        singlePivotHeader: Text(title),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24 * _s),
        children: [_text(text, 22)],
      ),
    ),
  );
  void _photoPage(int index) => _open<void>(
    MetroPageScaffold(
      body: _Album(initial: index, photos: _photos),
    ),
  );
  Widget _image(int id, BoxFit fit) =>
      Image.asset('$startAssets/sample_photo_tile_0$id.jpg', fit: fit);

  Future<void> _edit() async {
    final selected = widget.members.toSet();
    final result = await _open<List<int>>(
      MetroPageScaffold(
        header: MetroPageHeader(
          title: Text(widget.name),
          singlePivotHeader: const Text('members'),
        ),
        body: StatefulBuilder(
          builder: (page, update) => Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 24 * _s),
                  children: [
                    for (var i = 0; i < widget.contacts.length; i++)
                      Row(
                        children: [
                          SizedBox.square(dimension: 62 * _s, child: _photo(i)),
                          const SizedBox(width: 17 * _s),
                          Expanded(
                            child: _text(widget.contacts[i], 20, lines: 1),
                          ),
                          ToggleSwitchBase(
                            value: selected.contains(i),
                            onChanged: room && i == 0
                                ? null
                                : (v) => update(() {
                                    if (v) {
                                      selected.add(i);
                                    } else {
                                      selected.remove(i);
                                    }
                                  }),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: MetroButton(
                  onTap: () => Navigator.pop(page, selected.toList()),
                  child: const Text('save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      widget.members
        ..clear()
        ..addAll(result);
    });
  }

  // GroupMemberToken_TemplateContact_NormalSize and both grids' LayoutSpacing.
  Widget _members() => Wrap(
    spacing: 12 * _s,
    runSpacing: 12 * _s,
    children: [
      for (final id in widget.members)
        Tile(
          onTap: () => _profile(id),
          child: SizedBox.square(
            dimension: 173 * _s,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _photo(id),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0xaa000000)],
                      stops: [.53, 1],
                    ),
                  ),
                ),
                Positioned(
                  left: 12 * _s,
                  right: 4 * _s,
                  bottom: 12 * _s,
                  child: _text(
                    widget.contacts[id].split(' ').first,
                    30,
                    weight: UixFontWeight.semiLight,
                    color: _white,
                    lines: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
  Widget _gallery() => Wrap(
    children: [
      for (var i = 0; i < _photos.length; i++)
        Tile(
          onTap: () => _photoPage(i),
          child: SizedBox.square(
            dimension: 132 * _s,
            child: _image(_photos[i], BoxFit.cover),
          ),
        ),
    ],
  );
  MetroAppBarButton _command(String label, String asset, VoidCallback action) =>
      MetroAppBarButton(
        label: label,
        icon: Image.asset('$_assets/$asset.png', excludeFromSemantics: true),
        onPressed: action,
      );
  void _compose(String title) => _open<void>(
    MetroPageScaffold(
      header: MetroPageHeader(
        title: Text(widget.name),
        singlePivotHeader: Text(title),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24 * _s),
        child: _Conversation(
          contacts: widget.contacts,
          messages: List<(int, String)>.empty(growable: true),
          recipients: widget.members.map((i) => widget.contacts[i]).join(', '),
        ),
      ),
    ),
  );
  MetroApplicationBar? get _bar {
    if (_pane == 0) {
      return MetroApplicationBar(
        buttons: [
          if (room) _command('email', 'email', () => _compose('send email')),
          _command('members', 'members', _edit),
        ],
      );
    }
    if (!room) return null;
    if (_pane == 1) {
      return MetroApplicationBar(
        buttons: [
          _command(
            'chat',
            'sms',
            () =>
                _open<void>(
                  MetroPageScaffold(
                    header: MetroPageHeader(
                      title: Text(widget.name),
                      singlePivotHeader: const Text('chat'),
                    ),
                    body: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24 * _s),
                      child: _Conversation(
                        contacts: widget.contacts,
                        messages: widget.roomData!.chat,
                      ),
                    ),
                  ),
                ).then((_) {
                  if (mounted) setState(() {});
                }),
          ),
        ],
      );
    }
    if (_pane == 4) {
      return MetroApplicationBar(
        buttons: [
          _command('new', 'new', () async {
            final note = await _open<String>(const _NoteEditor());
            if (mounted && note != null) {
              setState(
                () => widget.roomData!.notes.insert(0, (
                  note.split('\n').first,
                  note,
                )),
              );
            }
          }),
        ],
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => MetroPageScaffold(
    key: _key,
    extendBodyToApplicationBar: false,
    applicationBar: _bar,
    header: room
        ? null
        : MetroPageHeader(
            title: Text(widget.name),
            minimumPadding: const EdgeInsets.only(left: 24 * _s, top: 22 * _s),
            titleGap: 9 * _s,
          ),
    body: room ? _room() : _group(),
  );

  // ContactsApp!GroupCard 0x6f5..0x741. English resources say "group".
  Widget _group() {
    final posts = [
      for (var i = 0; i < _posts.length; i++)
        if (widget.members.contains(_posts[i].$1)) i,
    ];
    return Pivot(
      onPageChanged: (_, i) => setState(() => _pane = i),
      items: [
        PivotItem(
          title: const Text('group'),
          page: ListView(
            padding: const EdgeInsets.only(top: 11 * _s, bottom: 36 * _s),
            children: [
              if (widget.members.isEmpty)
                MetroButton(onTap: _edit, child: const Text('add members'))
              else ...[
                _members(),
                _gap(36),
                for (final label in ['text+chat', 'send email'])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 36 * _s),
                    child: Tile(
                      onTap: () => _compose(label),
                      child: _text(label, 24, color: _accent(context)),
                    ),
                  ),
              ],
            ],
          ),
        ),
        PivotItem(
          title: const Text("what's new"),
          page: ListView(
            padding: EdgeInsets.zero,
            children: [
              if (posts.isEmpty) _text('No updates', 22),
              for (final index in posts)
                _feedPost(context, index, widget.contacts, _profile),
            ],
          ),
        ),
        PivotItem(
          title: const Text('photos'),
          page: ListView(
            padding: const EdgeInsets.only(top: 2 * _s),
            children: [
              if (widget.members.isNotEmpty) ...[
                _gallery(),
                _gap(24),
                _text('albums from', 20, color: _accent(context)),
              ],
              for (final id in widget.members)
                SingleLineListItem(
                  headerText: widget.contacts[id],
                  onTap: () => _photoPage(id % _photos.length),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // RoomsApp!RoomCard 0xdfd..0xef9, 0x11ae, 0x1255. The calendar alone
  // has a standard Panorama header. Other headers scroll with their pane.
  Widget _room() {
    MetroPanoramaItem pane(String title, List<Widget> children) =>
        MetroPanoramaItem.custom(
          child: ListView(
            key: PageStorageKey(title),
            primary: false,
            padding: const EdgeInsets.only(top: 18 * _s, bottom: 36 * _s),
            children: [
              _text(
                title,
                50,
                weight: UixFontWeight.semiLight,
                lines: 1,
                color: _white,
              ),
              _gap(38),
              ...children,
            ],
          ),
        );
    return MetroPanorama(
      title: Text(widget.name),
      titleStyle: const TextStyle(color: _white),
      background: SizedBox(
        width: 1100 * _s,
        child: Image.asset(
          '$_assets/room.jpg',
          fit: BoxFit.cover,
          color: const Color(0xa6000000),
          colorBlendMode: BlendMode.srcOver,
        ),
      ),
      onPageChange: (i) => setState(() => _pane = i),
      items: [
        pane('members', [_members()]),
        pane('chat', [
          for (final (id, message) in widget.roomData!.chat.reversed)
            _ChatLine(
              widget.contacts[id],
              message,
              () => _profile(id),
              onPhoto: true,
            ),
        ]),
        MetroPanoramaItem(
          title: const Text('calendar', style: TextStyle(color: _white)),
          child: ListView(
            primary: false,
            padding: EdgeInsets.zero,
            children: [
              _text('Sunday', 22, color: _white),
              _gap(24),
              for (final (time, title, place) in _events)
                Tile(
                  onTap: () => _detail(title, '$time\n$place'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _text(time, 17, color: _white),
                      _gap(8),
                      _text(title, 24, color: _white),
                      _gap(6),
                      _text(place, 17, color: _white),
                      _gap(36),
                    ],
                  ),
                ),
            ],
          ),
        ),
        pane('photos', [
          _gallery(),
          _gap(22),
          Tile(
            onTap: () => _photoPage(0),
            child: _text('see all photos', 20, color: _white),
          ),
        ]),
        pane('notes', [
          for (final (title, body) in widget.roomData!.notes)
            Tile(
              onTap: () => _detail(title, body),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _text(title, 24, color: _white),
                  _gap(8),
                  _text(body, 17, color: _white),
                  _gap(36),
                ],
              ),
            ),
        ]),
      ],
    );
  }
}

class _ChatLine extends StatelessWidget {
  const _ChatLine(this.name, this.message, this.onTap, {this.onPhoto = false});
  final String name, message;
  final VoidCallback? onTap;
  final bool onPhoto;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 24 * _s, right: 16 * _s),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Tile(
          onTap: onTap,
          child: _text(
            name,
            17,
            weight: UixFontWeight.semiBold,
            color: onPhoto ? _white : _accent(context),
          ),
        ),
        _gap(8),
        _text(message, 21, color: onPhoto ? _white : null),
      ],
    ),
  );
}

class _Conversation extends StatefulWidget {
  const _Conversation({
    required this.contacts,
    required this.messages,
    this.recipients,
  });
  final List<String> contacts;
  final List<(int, String)> messages;
  final String? recipients;
  @override
  State<_Conversation> createState() => _ConversationState();
}

class _ConversationState extends State<_Conversation> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _send() {
    final value = _controller.text.trim();
    if (value.isEmpty) return;
    setState(() => widget.messages.add((0, value)));
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: ListView(
          reverse: true,
          padding: EdgeInsets.zero,
          children: [
            for (final (id, text) in widget.messages.reversed)
              _ChatLine(widget.contacts[id], text, null),
            if (widget.recipients != null) _text(widget.recipients!, 17),
          ],
        ),
      ),
      UixEditBox(
        controller: _controller,
        focusNode: _focus,
        backgroundImage: _editImage(context),
        placeholder: 'type a message',
        onSubmitted: (_) => _send(),
      ),
      SafeArea(
        top: false,
        child: MetroButton(onTap: _send, child: const Text('send')),
      ),
    ],
  );
}

class _NoteEditor extends StatefulWidget {
  const _NoteEditor();
  @override
  State<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<_NoteEditor> {
  final _textController = TextEditingController();
  final _focus = FocusNode();
  @override
  void dispose() {
    _textController.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _save() {
    if (_textController.text.trim().isNotEmpty) {
      Navigator.pop(context, _textController.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) => MetroPageScaffold(
    header: const MetroPageHeader(
      title: Text('Family Room'),
      singlePivotHeader: Text('new note'),
    ),
    body: ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24 * _s),
      children: [
        UixEditBox(
          controller: _textController,
          focusNode: _focus,
          backgroundImage: _editImage(context),
          placeholder: 'note',
          onSubmitted: (_) => _save(),
        ),
        MetroButton(onTap: _save, child: const Text('save')),
      ],
    ),
  );
}

class _Album extends StatefulWidget {
  const _Album({required this.initial, required this.photos});
  final int initial;
  final List<int> photos;
  @override
  State<_Album> createState() => _AlbumState();
}

class _AlbumState extends State<_Album> {
  late final _controller = PageController(initialPage: widget.initial);
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageView.builder(
    controller: _controller,
    itemCount: widget.photos.length,
    itemBuilder: (_, i) => Center(
      child: Image.asset(
        '$startAssets/sample_photo_tile_0${widget.photos[i]}.jpg',
        fit: BoxFit.contain,
      ),
    ),
  );
}
