import 'package:windows_phone_simulator/apps/people/people.dart';
import 'package:flutter/material.dart';
import 'package:metro_ui/app.dart';
import 'package:windows_phone_simulator/apps/livetiledemo/livephotodemo.dart';
import 'package:windows_phone_simulator/apps/settings/settings_page.dart';
import 'package:windows_phone_simulator/simulator_settings.dart';
import 'package:windows_phone_simulator/apps/about/about.dart';
import 'package:windows_phone_simulator/apps/livebadgechanger/livebadgechanger.dart';
import 'package:windows_phone_simulator/apps/customtiledemo/customtiledemo.dart';
import 'package:windows_phone_simulator/apps/messaging/messaging.dart';
import 'package:windows_phone_simulator/apps/panorama_page.dart';
import 'package:windows_phone_simulator/apps/swipepagedemo/swipepagedemo.dart';
import 'package:windows_phone_simulator/apps/phone/phone.dart';
import 'package:windows_phone_simulator/apps/theme_demo/theme_demo.dart';
import 'package:windows_phone_simulator/demo_page.dart';
import 'package:windows_phone_simulator/splashscreen_page.dart';

void main() {
  // ─── 各页面在此自注册到开始菜单 ─────────────────────────
  // 其他页面只需在自己的文件中定义静态 register() 方法，
  // 然后在这里调用即可，无需修改 launcher.dart。
  DemoPage.register();
  AboutPage.register();
  PhoneApp.register();
  PeopleApp.register();
  ThemeDemoPage.register();
  SettingsPage.register();
  CustomTileDemoApp.register();
  LiveBadgeChangerDemoApp.register();
  SwipePageDemoApp.register();
  MessagingApp.register();
  PanoramaPage.register();
  TileExample.registerAll();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.startMenuColumns = 4});

  final int startMenuColumns;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late SimulatorSettings _settings = SimulatorSettings(
    columns: widget.startMenuColumns,
  );

  @override
  Widget build(BuildContext context) => SimulatorSettingsScope(
    settings: _settings,
    onChanged: (settings) => setState(() => _settings = settings),
    child: MetroApp(
      title: 'Flutter Demo',
      metroColor: _settings.accent,
      themeMode: _settings.effectiveThemeMode,
      highContrast: _settings.effectiveHighContrast,
      useWVGAMode: _settings.useWVGAMode,
      version: _settings.version,
      home: Splashscreen(startMenuColumns: widget.startMenuColumns),
    ),
  );
}
