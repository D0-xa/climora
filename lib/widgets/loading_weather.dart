import 'package:material_ui/material_ui.dart';

import 'package:climora/l10n/l10n.dart';
import 'package:climora/theme/climora_colors.dart';

import 'current_weather.dart';
import 'layout.dart';

/// Grey shapes where the weather is about to be, below the search bar.
class LoadingWeather extends StatefulWidget {
  const LoadingWeather({super.key});

  @override
  State<LoadingWeather> createState() => _LoadingWeatherState();
}

class _LoadingWeatherState extends State<LoadingWeather>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.5,
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The header's height, without the search bar and the space around it.
    final header =
        CurrentWeatherHeader.minHeight(context) -
        MediaQuery.viewPaddingOf(context).top -
        8 -
        56;

    return Semantics(
      label: context.texts.loadingWeather,
      liveRegion: true,
      container: true,
      child: FadeTransition(
        opacity: _pulse,
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: Column(
            children: [
              Container(
                constraints: BoxConstraints(minHeight: header, maxWidth: 640),
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                alignment: Alignment.topLeft,
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 10,
                  children: [
                    _Shape(width: 130, height: 16),
                    _Shape(width: 170, height: 70),
                    _Shape(width: 140, height: 14),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const PaneLayout(
                first: [
                  _LoadingSection(child: _Shape(height: 138)),
                  _LoadingSection(
                    child: Column(
                      spacing: 4,
                      children: [
                        _Shape(height: 54),
                        _Shape(height: 54),
                        _Shape(height: 54),
                        _Shape(height: 54),
                        _Shape(height: 54),
                        _Shape(height: 54),
                        _Shape(height: 54),
                        _Shape(height: 54),
                      ],
                    ),
                  ),
                ],
                second: [
                  _LoadingSection(
                    child: CardGrid(
                      children: [
                        _Shape(height: 170),
                        _Shape(height: 170),
                        _Shape(height: 170),
                        _Shape(height: 170),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadingSection extends StatelessWidget {
  const _LoadingSection({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: cardGap,
    children: [const _Shape(width: 110, height: 16), child],
  );
}

class _Shape extends StatelessWidget {
  const _Shape({required this.height, this.width = double.infinity});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: context.colors.placeholder,
      borderRadius: BorderRadius.circular(height < 20 ? 6 : 12),
    ),
  );
}
