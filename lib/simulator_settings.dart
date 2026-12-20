import 'package:flutter/widgets.dart';
import 'package:metro_ui/app.dart';
import 'package:metro_ui/metro_theme_extensions.dart';

class SimulatorSettings {
  const SimulatorSettings({
    this.accent = const Color(0xffe51400),
    this.themeMode = MetroThemeMode.dark,
    this.highContrast = false,
    this.followSystem = false,
    this.version = MetroDesignVersion.wp81,
    this.useWVGAMode = true,
    this.columns = 4,
  });

  final Color accent;
  final MetroThemeMode themeMode;
  final bool highContrast;
  final bool followSystem;
  final MetroDesignVersion version;
  final bool useWVGAMode;
  final int columns;

  int get startMenuColumns => version == MetroDesignVersion.wp7 ? 4 : columns;
  MetroThemeMode get effectiveThemeMode =>
      followSystem ? MetroThemeMode.system : themeMode;
  bool? get effectiveHighContrast => followSystem ? null : highContrast;

  SimulatorSettings copyWith({
    Color? accent,
    MetroThemeMode? themeMode,
    bool? highContrast,
    bool? followSystem,
    MetroDesignVersion? version,
    bool? useWVGAMode,
    int? columns,
  }) => SimulatorSettings(
    accent: accent ?? this.accent,
    themeMode: themeMode ?? this.themeMode,
    highContrast: highContrast ?? this.highContrast,
    followSystem: followSystem ?? this.followSystem,
    version: version ?? this.version,
    useWVGAMode: useWVGAMode ?? this.useWVGAMode,
    columns: columns ?? this.columns,
  );
}

class SimulatorSettingsScope extends InheritedWidget {
  const SimulatorSettingsScope({
    super.key,
    required this.settings,
    required this.onChanged,
    required super.child,
  });

  final SimulatorSettings settings;
  final ValueChanged<SimulatorSettings> onChanged;

  static SimulatorSettingsScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SimulatorSettingsScope>();

  @override
  bool updateShouldNotify(SimulatorSettingsScope oldWidget) =>
      settings != oldWidget.settings;
}
