import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:metro_ui/application_bar.dart';
import 'package:metro_ui/page_scaffold.dart';
import 'package:metro_ui/uix_metrics.dart';
import 'package:metro_ui/widgets/page_header.dart';
import 'package:metro_ui/widgets/pivot.dart';
import 'package:windows_phone_simulator/app_registry.dart';
import 'package:windows_phone_simulator/start_menu.dart';

import '../sample_count_tile.dart';

class MessagingApp extends StatefulWidget {
  const MessagingApp({super.key});

  static Widget appIcon(double height) =>
      Image.asset('$startAssets/sms.png', height: height);
  static void register() {
    AppRegistry().register(
      App(
        id: 'com.ms.messaging',
        name: 'Messaging',
        //themeColor: Colors.purple,
        icon: appIcon(32), // 应用列表图标
        page: const MessagingApp(),
        tile: const SampleCountTile(title: 'Messaging', asset: 'sms'),
      ),
    );
  }

  @override
  State<MessagingApp> createState() => _MessagingAppState();
}

class _MessagingAppState extends State<MessagingApp> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return MetroPageScaffold(
      //backgroundColor: Colors.blueGrey,
      header: const MetroPageHeader(
        title: Text('CHINA UNICOM'),
        titleGap: 24 * uixScale,
      ),
      applicationBar: MetroApplicationBar(
        backgroundColor: Colors.grey[900],
        buttons: [
          MetroAppBarButton(
            icon: SvgPicture.asset(
              'images/icons/phone_appbar_voicemail.svg',
              fit: BoxFit.contain,
              colorFilter: const ColorFilter.mode(
                Colors.white,
                BlendMode.srcIn,
              ),
            ),
            label: 'voicemail',
            onPressed: () {},
          ),
          MetroAppBarButton(
            icon: SvgPicture.asset(
              'images/icons/phone_appbar_keypad.svg',
              fit: BoxFit.contain,
              colorFilter: const ColorFilter.mode(
                Colors.white,
                BlendMode.srcIn,
              ),
            ),
            label: 'keypad',
            onPressed: () {},
          ),
          MetroAppBarButton(
            icon: SvgPicture.asset(
              'images/icons/phone_appbar_people.svg',
              fit: BoxFit.contain,
              colorFilter: const ColorFilter.mode(
                Colors.white,
                BlendMode.srcIn,
              ),
            ),
            label: 'people',
            onPressed: () {},
          ),
          MetroAppBarButton(
            icon: SvgPicture.asset(
              'images/icons/phone_appbar_search.svg',
              fit: BoxFit.contain,
              colorFilter: const ColorFilter.mode(
                Colors.white,
                BlendMode.srcIn,
              ),
            ),
            label: 'search',
            onPressed: () {},
          ),
        ],
        menuItems: [
          MetroAppBarMenuItem(label: 'delete all', onPressed: () {}),
          MetroAppBarMenuItem(label: 'settings', onPressed: () {}),
          MetroAppBarMenuItem(label: 'blocked calls', onPressed: () {}),
        ],
      ),
      body: Builder(
        // 使用 Builder 来获取正确的 context
        builder: (scaffoldContext) {
          return const Pivot(
            items: [
              PivotItem(title: Text('system'), page: Text("data")),
              PivotItem(title: Text('applications'), page: Text("data")),
            ],
          );
        },
      ),
    );
  }
}
