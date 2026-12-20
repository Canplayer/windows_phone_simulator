import 'dart:async';

import 'package:flutter/widgets.dart';

import '../start_menu.dart';

/// Demo data only. The template owns layout and number transitions.
class SampleCountTile extends StatefulWidget {
  const SampleCountTile({
    super.key,
    required this.asset,
    required this.title,
    this.icon,
  });
  final String asset, title;
  final Widget? icon;
  @override
  State<SampleCountTile> createState() => _SampleCountTileState();
}

class _SampleCountTileState extends State<SampleCountTile> {
  int _count = 0;
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _schedule();
  }

  void _schedule() {
    const delays = [2000, 500, 500, 1000, 2000];
    if (_count < delays.length) {
      _timer = Timer(Duration(milliseconds: delays[_count]), () {
        setState(() => _count++);
        _schedule();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LiveTile.iconic(
    title: widget.title,
    count: _count,
    icon:
        widget.icon ??
        Image.asset('$startAssets/${widget.asset}.png', fit: BoxFit.contain),
    smallIcon: Image.asset(
      '$startAssets/${widget.asset}_small.png',
      fit: BoxFit.contain,
    ),
  );
}
