part of 'people.dart';

// Local preview data only. No dial, message or account permissions.
class _Profile extends StatelessWidget {
  const _Profile(this.name, this.id);
  final String name;
  final int id;
  @override
  Widget build(BuildContext context) => MetroPageScaffold(
    header: MetroPageHeader(
      title: Text(name.toUpperCase()),
      singlePivotHeader: const Text('profile'),
    ),
    body: ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24 * _s),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox.square(dimension: 173 * _s, child: _photo(id)),
        ),
        _gap(24),
        for (final item in [
          (
            'call mobile',
            '(206) 555-01${(id % 100).toString().padLeft(2, "0")}',
          ),
          ('text', 'mobile'),
          (
            'send email',
            "${name.toLowerCase().replaceAll(' ', '.')}@example.com",
          ),
        ])
          DoubleLineListItem(headerText: item.$1, subHeaderText: item.$2),
      ],
    ),
  );
}

class _NameEditor extends StatefulWidget {
  const _NameEditor({required this.group});
  final bool group;
  @override
  State<_NameEditor> createState() => _NameEditorState();
}

class _NameEditorState extends State<_NameEditor> {
  final _name = TextEditingController();
  final _focus = FocusNode();
  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) => MetroPageScaffold(
    header: MetroPageHeader(
      title: const Text('PEOPLE'),
      singlePivotHeader: Text(widget.group ? 'new group' : 'new contact'),
    ),
    body: ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24 * _s),
      children: [
        UixEditBox(
          controller: _name,
          focusNode: _focus,
          backgroundImage: _editImage(context),
          placeholder: 'name',
          onSubmitted: (_) => _save(),
        ),
        MetroButton(onTap: _save, child: const Text('save')),
      ],
    ),
  );
}

class _SortPage extends StatelessWidget {
  const _SortPage({required this.lastName});
  final bool lastName;
  @override
  Widget build(BuildContext context) => MetroPageScaffold(
    header: const MetroPageHeader(
      title: Text('SETTINGS'),
      singlePivotHeader: Text('people'),
    ),
    body: ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24 * _s),
      children: [
        _text('Sort list by', 17),
        for (final last in [false, true])
          SingleLineListItem(
            headerText: last ? 'last name' : 'first name',
            headerStyle: TextStyle(
              color: lastName == last ? _accent(context) : null,
            ),
            onTap: () => Navigator.pop(context, last),
          ),
      ],
    ),
  );
}
