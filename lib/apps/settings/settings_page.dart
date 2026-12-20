import 'package:flutter/material.dart';
import 'package:metro_ui/app.dart';
import 'package:metro_ui/metro_theme_extensions.dart';
import 'package:metro_ui/page_scaffold.dart';
import 'package:metro_ui/uix_metrics.dart';
import 'package:metro_ui/widgets/list_picker.dart';
import 'package:metro_ui/widgets/page_header.dart';
import 'package:metro_ui/widgets/toggle_switch.dart';
import 'package:windows_phone_simulator/app_registry.dart';
import 'package:windows_phone_simulator/simulator_settings.dart';
import 'package:windows_phone_simulator/start_menu.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  static const _icon = Icon(Icons.settings);
  static final _accents = {
    const Color(0xffe51400): 'red',
    const Color(0xfff09609): 'orange',
    const Color(0xff8cbf26): 'lime',
    const Color(0xff339933): 'green',
    const Color(0xff00aba9): 'teal',
    const Color(0xff1ba1e2): 'blue',
    const Color(0xffa200ff): 'purple',
    const Color(0xffe671b8): 'pink',
  };

  static void register() {
    AppRegistry().register(
      App(
        id: 'com.canplayer.settings',
        name: 'Settings',
        icon: _icon,
        page: const SettingsPage(),
        tile: LiveTile.iconic(
          title: 'Settings',
          icon: Image.asset('$startAssets/settings.png', fit: BoxFit.contain),
          smallIcon: Image.asset(
            '$startAssets/settings_small.png',
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = SimulatorSettingsScope.maybeOf(context)!;
    final settings = scope.settings;
    final update = scope.onChanged;
    const gap = SizedBox(height: 24 * uixScale);
    return MetroPageScaffold(
      header: const MetroPageHeader(singlePivotHeader: Text('settings')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24 * uixScale),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ToggleSwitch(
              label: 'follow system',
              value: settings.followSystem,
              onChanged: (value) =>
                  update(settings.copyWith(followSystem: value)),
            ),
            const Text('Follow system light, dark and high contrast settings.'),
            gap,
            const Text('theme color'),
            ListPicker<Color>(
              title: 'theme color',
              items: _accents.keys.toList(),
              value: settings.accent,
              itemLabel: (color) => _accents[color]!,
              onChanged: (value) => update(settings.copyWith(accent: value)),
            ),
            gap,
            ToggleSwitch(
              label: 'light theme',
              value: Theme.of(context).brightness == Brightness.light,
              onChanged: settings.followSystem
                  ? null
                  : (value) => update(
                      settings.copyWith(
                        themeMode: value
                            ? MetroThemeMode.light
                            : MetroThemeMode.dark,
                      ),
                    ),
            ),
            gap,
            ToggleSwitch(
              label: 'high contrast',
              value: MetroSystemThemeData.of(context).highContrast,
              onChanged: settings.followSystem
                  ? null
                  : (value) => update(settings.copyWith(highContrast: value)),
            ),
            gap,
            const Text('system style'),
            ListPicker<MetroDesignVersion>(
              title: 'system style',
              items: MetroDesignVersion.values,
              value: settings.version,
              itemLabel: (version) => switch (version) {
                MetroDesignVersion.wp7 => 'Windows Phone 7',
                MetroDesignVersion.wp8 => 'Windows Phone 8',
                MetroDesignVersion.wp81 => 'Windows Phone 8.1',
              },
              onChanged: (value) => update(settings.copyWith(version: value)),
            ),
            if (settings.version != MetroDesignVersion.wp7) ...[
              gap,
              const Text('Start screen columns'),
              ListPicker<int>(
                title: 'Start screen columns',
                items: const [4, 6],
                value: settings.columns,
                itemLabel: (columns) => '$columns columns',
                onChanged: (value) => update(settings.copyWith(columns: value)),
              ),
            ],
            gap,
            ToggleSwitch(
              label: 'WVGA mode',
              value: settings.useWVGAMode,
              onChanged: (value) =>
                  update(settings.copyWith(useWVGAMode: value)),
            ),
          ],
        ),
      ),
    );
  }
}
