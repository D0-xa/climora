import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/format/weather_format.dart';
import 'package:climora/models/forecast.dart';
import 'package:climora/state/forecast.dart';
import 'package:climora/state/services.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';
import 'package:climora/widgets/condition_cards.dart';
import 'package:climora/widgets/hour_details.dart';
import 'package:climora/widgets/hour_forecast.dart';
import 'package:climora/widgets/layout.dart';

/// One tab for each day of the forecast on the main screen.
class ForecastScreen extends ConsumerStatefulWidget {
  const ForecastScreen({required this.initialIndex, super.key});

  final int initialIndex;

  @override
  ConsumerState<ForecastScreen> createState() => _ForecastScreenState();
}

class _ForecastScreenState extends ConsumerState<ForecastScreen> {
  late int _index = widget.initialIndex;

  @override
  Widget build(BuildContext context) {
    final forecast = ref.watch(forecastProvider.select((s) => s.forecast))!;
    final now = forecast.clock.local(ref.watch(nowProvider)());
    final days = forecast.days;
    final background = skyColor(days[_index].sky.id, dark: context.isDark);

    return DefaultTabController(
      length: days.length,
      initialIndex: _index,
      animationDuration: Durations.long2,
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: background,
          scrolledUnderElevation: 2,
          title: Text('${days.length}-day forecast'),
          bottom: TabBar(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            labelPadding: const EdgeInsets.symmetric(horizontal: 5),
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicatorColor: context.colors.summary,
            indicatorPadding: const EdgeInsets.symmetric(horizontal: 11),
            dividerHeight: 0.8,
            dividerColor: context.colors.outline,
            splashFactory: NoSplash.splashFactory,
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            onTap: (index) => setState(() => _index = index),
            tabs: [
              for (final (i, day) in days.indexed)
                Tab(
                  height: _DayTab.heightFor(context.textScale),
                  child: _DayTab(day: day, now: now, selected: i == _index),
                ),
            ],
          ),
        ),
        // One page for every day, not one each, so the gauges can move from one
        // day's values to the next.
        body: _DayPage(day: days[_index], now: now, isToday: _index == 0),
      ),
    );
  }
}

class _DayTab extends ConsumerWidget {
  const _DayTab({
    required this.day,
    required this.now,
    required this.selected,
  });

  /// Keeps the card clear of the line that marks the selected day.
  static const gapBelow = 4.0;

  static const _iconSize = 40.0;

  /// The icons have wide transparent edges, which these leave out.
  static const _visibleIcon = Size(_iconSize * 0.7, _iconSize * 0.56);

  /// Room for two lines of text around the icon.
  static double heightFor(double textScale) =>
      52 + 38 * textScale + gapBelow;

  final DayWeather day;
  final DateTime now;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formatProvider);
    final colors = context.colors;
    final text = DefaultTextStyle.of(
      context,
    ).style.copyWith(color: Theme.of(context).colorScheme.onSurface);

    return AnimatedContainer(
      duration: Durations.long2,
      curve: Curves.easeIn,
      margin: const EdgeInsets.only(bottom: gapBelow),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      // Keeps the cards even when some days have shorter temperatures.
      constraints: const BoxConstraints(minWidth: 56),
      decoration: BoxDecoration(
        color: selected ? colors.selectedTab : colors.tab,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(formatDay(day.date, DayStyle.weekday, now: now), style: text),
          SizedBox.fromSize(
            size: _visibleIcon,
            child: OverflowBox(
              maxWidth: _iconSize,
              maxHeight: _iconSize,
              child: Image.asset(weatherIcon(day.sky.icon)),
            ),
          ),
          HighLow(
            max: format.temperature(day.max),
            min: format.temperature(day.min),
            style: text.copyWith(fontSize: 12, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

class _DayPage extends ConsumerWidget {
  const _DayPage({
    required this.day,
    required this.now,
    required this.isToday,
  });

  final DayWeather day;
  final DateTime now;
  final bool isToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formatProvider);
    final conditions = day.conditions;

    return SingleChildScrollView(
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(top: 20, bottom: 24),
        child: PaneLayout(
          first: [
            _CrossFade(
              child: Column(
                key: ValueKey(day.date),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: sectionGap,
                children: [
                  _headline(context, format),
                  if (day.hours.isNotEmpty)
                    HourForecast(hours: day.hours, now: now, isToday: isToday),
                ],
              ),
            ),
          ],
          second: [
            Section(
              title: 'Daily conditions',
              child: CardGrid(
                children: [
                  WindCard(conditions, title: 'Max wind'),
                  HumidityCard(conditions, title: 'Average humidity'),
                  UvCard(conditions, title: 'Max UV index'),
                  SunCard(conditions, now: isToday ? now : null),
                ],
              ),
            ),
            if (day.hours.isNotEmpty)
              HourDetails(day: day, now: now, isToday: isToday),
          ],
        ),
      ),
    );
  }

  Widget _headline(BuildContext context, WeatherFormat format) {
    final text = Theme.of(context).textTheme.bodySmall!;
    final description = [
      day.sky.description,
      day.summary,
    ].where((text) => text.isNotEmpty).join('\n');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(formatDay(day.date, DayStyle.long, now: now), style: text),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              HighLow(
                max: format.temperature(day.max),
                min: format.temperature(day.min),
                style: const TextStyle(
                  fontSize: 56,
                  fontWeight: FontWeight.w500,
                  height: 1.2,
                ),
              ),
              Image.asset(weatherIcon(day.sky.icon), scale: 1.45),
            ],
          ),
        ),
        Text(
          description,
          style: text.copyWith(color: context.colors.summary),
        ),
      ],
    );
  }
}

/// Fades between two children, while what is below slides to fit the new one.
class _CrossFade extends StatelessWidget {
  const _CrossFade({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: Durations.medium2,
    curve: Curves.easeInOut,
    alignment: Alignment.topCenter,
    child: AnimatedSwitcher(
      duration: Durations.medium2,
      layoutBuilder:
          (current, previous) => Stack(
            children: [
              for (final old in previous)
                Positioned(top: 0, left: 0, right: 0, child: old),
              if (current != null) current,
            ],
          ),
      child: child,
    ),
  );
}
