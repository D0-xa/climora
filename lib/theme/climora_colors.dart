import 'package:material_ui/material_ui.dart';

/// Climora's own colours, one set per brightness.
///
/// Read them with `context.colors`. Because they are part of the theme,
/// switching between light and dark updates every screen.
@immutable
class ClimoraColors extends ThemeExtension<ClimoraColors> {
  const ClimoraColors({
    required this.card,
    required this.heading,
    required this.muted,
    required this.rain,
    required this.link,
    required this.accent,
    required this.onAccent,
    required this.summary,
    required this.chip,
    required this.chipBorder,
    required this.chipText,
    required this.noon,
    required this.horizon,
    required this.dusk,
    required this.night,
    required this.moon,
    required this.outline,
    required this.dialog,
    required this.dialogTile,
    required this.dialogIcon,
    required this.avatar,
    required this.tab,
    required this.selectedTab,
    required this.loadingBackground,
    required this.placeholder,
    required this.alert,
    required this.onAlert,
  });

  static final light = ClimoraColors(
    card: const Color(0xfffcfcfe),
    heading: const Color(0xff001d33),
    muted: const Color(0xff3c4f58),
    rain: const Color(0xff226daa),
    link: const Color(0xff28577d),
    accent: const Color(0xff0050dc),
    onAccent: Colors.white,
    summary: const Color(0xff24576f),
    chip: const Color(0xffe0edff),
    chipBorder: Colors.blueGrey.shade100,
    chipText: const Color(0xff012a4b),
    noon: const Color(0xffff8a1f),
    horizon: const Color(0xffffe0bd),
    dusk: const Color(0xffc79ac6),
    night: const Color(0xff2b2e74),
    moon: const Color(0xff5a6aa8),
    outline: Colors.grey,
    dialog: const Color(0xffe6e8ee),
    dialogTile: Colors.white,
    dialogIcon: const Color(0xff575757),
    avatar: Colors.white,
    tab: Colors.white30,
    selectedTab: Colors.white,
    loadingBackground: Colors.white,
    placeholder: const Color(0xffe3e8ef),
    alert: const Color(0xffffdf9b),
    onAlert: const Color(0xff432c00),
  );

  static final dark = ClimoraColors(
    card: const Color(0xff091a2a),
    heading: const Color(0xffcde5ff),
    muted: const Color(0xffb9c9d9),
    rain: const Color(0xff86c1fc),
    link: const Color(0xffacd3ff),
    accent: const Color(0xffa9cdff),
    onAccent: const Color(0xff00256a),
    summary: const Color(0xff9accff),
    chip: const Color(0xff3b4858),
    chipBorder: Colors.grey.shade700,
    chipText: const Color(0xffb9c9d9),
    noon: const Color(0xffff8a1f),
    horizon: const Color(0xffffdcb8),
    dusk: const Color(0xffb489c2),
    night: const Color(0xff3a4796),
    moon: const Color(0xfff6ecc4),
    outline: Colors.grey.shade600,
    dialog: const Color(0xff494d50),
    dialogTile: const Color(0xff343637),
    dialogIcon: Colors.white70,
    avatar: const Color(0xff214868),
    tab: const Color(0x4d011d33),
    selectedTab: const Color(0xff011d33),
    loadingBackground: const Color(0xff141414),
    placeholder: const Color(0xff2a2f35),
    alert: const Color(0xff5b4200),
    onAlert: const Color(0xffffe6b3),
  );

  final Color card;
  final Color heading;

  /// Secondary text.
  final Color muted;
  final Color rain;
  final Color link;
  final Color accent;
  final Color onAccent;
  final Color summary;
  final Color chip;
  final Color chipBorder;
  final Color chipText;

  /// The sun card runs from [night] at midnight through [dusk] to [horizon],
  /// where the sun crosses it, and on to [noon].
  final Color noon;
  final Color horizon;
  final Color dusk;
  final Color night;
  final Color moon;
  final Color outline;
  final Color dialog;
  final Color dialogTile;
  final Color dialogIcon;

  /// Behind the weather icons in the search list.
  final Color avatar;
  final Color tab;
  final Color selectedTab;
  final Color loadingBackground;

  /// The shapes shown while the weather loads.
  final Color placeholder;

  /// One amber for every weather alert, because how severe one is isn't known.
  final Color alert;
  final Color onAlert;

  /// The two sets are only ever swapped whole, never adjusted.
  @override
  ClimoraColors copyWith() => this;

  @override
  ClimoraColors lerp(ClimoraColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

extension ClimoraTheme on BuildContext {
  ClimoraColors get colors => Theme.of(this).extension<ClimoraColors>()!;

  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  /// How much larger than normal the user has set text to be.
  double get textScale => MediaQuery.textScalerOf(this).scale(16) / 16;
}
