import 'package:material_ui/material_ui.dart';

import 'climora_colors.dart';

final lightTheme = _theme(
  ThemeData(),
  primary: const Color(0xff0457c5),
  colors: ClimoraColors.light,
  snackBarAction: const Color(0xff9cc7fb),
);

final darkTheme = _theme(
  ThemeData.dark(),
  primary: const Color(0xffdde8f3),
  colors: ClimoraColors.dark,
  snackBarText: Colors.grey.shade800,
  snackBarAction: const Color(0xff407bab),
);

/// Bundled, so that text looks the same on every phone and needs no download.
///
/// Only the regular and bold weights are, so Material's medium text, such as
/// buttons, is drawn as regular. Adding a medium file would make it heavier.
const _font = 'Roboto';

ThemeData _theme(
  ThemeData base, {
  required Color primary,
  required ClimoraColors colors,
  required Color snackBarAction,
  Color? snackBarText,
}) {
  final text = base.textTheme.apply(fontFamily: _font);

  return base.copyWith(
    extensions: [colors],
    colorScheme: ColorScheme.fromSeed(
      seedColor: Colors.blue,
      brightness: base.brightness,
      primary: primary,
    ),
    textTheme: text.copyWith(
      // Section headings.
      bodySmall: text.bodySmall!.copyWith(fontSize: 16),
      titleSmall: text.titleSmall!.copyWith(fontSize: 14),
      // The big number on a card.
      titleMedium: text.titleMedium!.copyWith(
        fontSize: 32,
        fontWeight: FontWeight.w400,
      ),
      labelSmall: text.labelSmall!.copyWith(
        fontSize: 11,
        color: colors.muted,
        fontWeight: FontWeight.normal,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      contentTextStyle: TextStyle(
        fontWeight: FontWeight.w500,
        color: snackBarText,
      ),
      behavior: SnackBarBehavior.floating,
      insetPadding: const EdgeInsets.all(20),
      actionTextColor: snackBarAction,
    ),
  );
}
