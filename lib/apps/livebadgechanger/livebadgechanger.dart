import 'package:flutter/material.dart';
import 'package:metro_ui/page_scaffold.dart';
import 'package:metro_ui/widgets/button.dart';
import 'package:metro_ui/widgets/page_header.dart';
import 'package:windows_phone_simulator/app_registry.dart';
import 'package:windows_phone_simulator/start_menu.dart';

class LiveBadgeChangerDemoApp extends StatefulWidget {
  const LiveBadgeChangerDemoApp({super.key});

  static final _count = ValueNotifier<int>(0);
  static Widget appIcon(double height) {
    return Icon(Icons.onetwothree, size: height, color: Colors.white);
  }

  static void register() {
    AppRegistry().register(
      App(
        id: 'com.demo.badgechanger',
        name: 'LiveBadge Demo',
        //themeColor: Colors.purple,
        icon: appIcon(32), // 应用列表图标
        page: const LiveBadgeChangerDemoApp(),
        tile: ValueListenableBuilder<int>(
          valueListenable: _count,
          builder: (context, count, _) => LiveTile.iconic(
            title: 'LiveBadge Demo',
            icon: const Icon(Icons.onetwothree),
            count: count,
          ),
        ),
      ),
    );
  }

  @override
  State<LiveBadgeChangerDemoApp> createState() =>
      _LiveBadgeChangerDemoAppState();
}

class _LiveBadgeChangerDemoAppState extends State<LiveBadgeChangerDemoApp> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return MetroPageScaffold(
      //backgroundColor: Colors.blueGrey,
      header: const MetroPageHeader(
        title: Text('FLUMETRO'),
        singlePivotHeader: Text('badge demo'),
      ),
      body: Builder(
        // 使用 Builder 来获取正确的 context
        builder: (scaffoldContext) {
          return Column(
            children: <Widget>[
              const SizedBox(height: 20),
              const Text(
                'Tap the button below to increment the live tile badge number.',
                style: TextStyle(fontSize: 20),
              ),
              // 按钮：点击后桌面上的 LiveBadge 磁贴角标 +1
              Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: MetroButton(
                  onTap: () {
                    LiveBadgeChangerDemoApp._count.value++;
                  },
                  child: const Text('Increment Badge'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
