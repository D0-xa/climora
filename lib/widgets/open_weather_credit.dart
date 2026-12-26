import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/state/services.dart';
import 'package:climora/theme/climora_colors.dart';

/// OpenWeather's licence asks for this wording, their logo and a link, where
/// people can see it. https://openweathermap.org/faq
class OpenWeatherCredit extends ConsumerWidget {
  const OpenWeatherCredit({super.key});

  static final _site = Uri.parse('https://openweathermap.org');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;

    return Semantics(
      link: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => ref.read(openLinkProvider)(_site),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              Text(
                // The licence sets the wording, so it isn't translated.
                'Weather data provided by OpenWeather',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: colors.muted),
              ),
              Image.asset(
                'assets/images/openweather${context.isDark ? '_dark' : ''}.png',
                height: 32,
                excludeFromSemantics: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
