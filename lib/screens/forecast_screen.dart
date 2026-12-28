import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/format/names.dart';
import 'package:climora/format/weather_format.dart';
import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/forecast.dart';
import 'package:climora/state/forecast.dart';
import 'package:climora/state/services.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';
import 'package:climora/widgets/condition_cards.dart';
import 'package:climora/widgets/day_forecast.dart' show describeDay;
import 'package:climora/widgets/hour_details.dart';
import 'package:climora/widgets/hour_forecast.dart';
import 'package:climora/widgets/layout.dart';
import 'package:climora/widgets/system_bars.dart';
import 'package:climora/widgets/weather_icon.dart';

/// One tab for each day of the forecast on the main screen.
class ForecastScreen extends ConsumerStatefulWidget {
  const ForecastScreen({required this.initialIndex, super.key});

  final int initialIndex;

  @override
  ConsumerState<ForecastScreen> createState() => _ForecastScreenState();
}

class _ForecastScreenState extends ConsumerState<ForecastScreen>
    with TickerProviderStateMixin {
  late List<DayWeather> _days;
  late int _index;
  late TabController _tabs;

  /// How far the finger has moved since it touched the page.
  double _dragged = 0;

  @override
  void initState() {
    super.initState();
    _days = ref.read(forecastProvider).forecast!.days;
    _index = widget.initialIndex;
    _tabs = _newTabs();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  TabController _newTabs() => TabController(
    length: _days.length,
    initialIndex: _index,
    animationDuration: Durations.long2,
    vsync: this,
  );

  /// Stays on the same date. After midnight the first day is gone, so each of
  /// the others has moved up by one.
  void _onNewDays(List<DayWeather> days) {
    final date = _days[_index].date;
    final index = days.indexWhere((day) => isSameDay(day.date, date));
    setState(() {
      final sameLength = days.length == _days.length;
      _days = days;
      _index = math.max(0, index);
      if (sameLength) {
        _tabs.index = _index;
      } else {
        // The tab bar still listens to the old one until it has been rebuilt.
        final old = _tabs;
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
        _tabs = _newTabs();
      }
    });
  }

  void _onSwipe(DragEndDetails details) {
    final speed = details.primaryVelocity ?? 0;
    final isFlick = speed.abs() > 300;
    final isLong = _dragged.abs() > MediaQuery.sizeOf(context).width / 4;
    if (!isFlick && !isLong) return;

    final next = _index + ((isFlick ? speed : _dragged) < 0 ? 1 : -1);
    if (next < 0 || next >= _days.length) return;
    setState(() => _index = next);
    _tabs.animateTo(next);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(forecastProvider.select((s) => s.forecast?.days), (_, days) {
      if (days != null) _onNewDays(days);
    });
    final forecast = ref.watch(forecastProvider.select((s) => s.forecast))!;
    final now = forecast.clock.local(ref.watch(nowProvider)());
    final days = _days;
    final background = skyColor(days[_index].sky.id, dark: context.isDark);
    final tabs = _TabSizes.fit(
      context,
      days: days,
      now: now,
      format: ref.watch(formatProvider),
    );

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        scrolledUnderElevation: 2,
        title: Text(context.texts.dayForecast(days.length)),
        bottom: TabBar(
          controller: _tabs,
          padding: const EdgeInsets.symmetric(horizontal: _TabSizes.barPadding),
          labelPadding: const EdgeInsets.symmetric(
            horizontal: _TabSizes.gap / 2,
          ),
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: context.colors.summary,
          indicatorPadding: EdgeInsets.symmetric(
            horizontal: _TabSizes.gap / 2 + tabs.widths[_index] * 0.12,
          ),
          dividerHeight: 0.8,
          dividerColor: context.colors.outline,
          splashFactory: NoSplash.splashFactory,
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          onTap: (index) => setState(() => _index = index),
          tabs: [
            for (final (i, day) in days.indexed)
              Tab(
                height: tabs.height,
                child: SizedBox(
                  width: tabs.widths[i],
                  child: _DayTab(
                    day: day,
                    now: now,
                    selected: i == _index,
                    compact: tabs.compact,
                  ),
                ),
              ),
          ],
        ),
      ),
      // One page for every day, not one each, so the gauges can move from one
      // day's values to the next. The rows of hours inside it scroll sideways
      // themselves, and get to do so first.
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (_) => _dragged = 0,
        onHorizontalDragUpdate: (details) => _dragged += details.primaryDelta!,
        onHorizontalDragEnd: _onSwipe,
        child: SystemBarBackdrop(
          color: background,
          hasAppBar: true,
          child: _DayPage(
            forecast,
            day: days[_index],
            now: now,
            isToday: _index == 0,
          ),
        ),
      ),
    );
  }
}

/// How the day tabs share the width of the screen.
///
/// With room for it, as on a phone on its side, a tab has its text on one line
/// with the icon below. That is wider but shorter, so more of the page shows.
/// Otherwise the text goes above and below the icon.
///
/// Tabs that all fit are stretched to fill the bar. If they don't, it scrolls.
class _TabSizes {
  const _TabSizes({
    required this.compact,
    required this.height,
    required this.widths,
  });

  factory _TabSizes.fit(
    BuildContext context, {
    required List<DayWeather> days,
    required DateTime now,
    required WeatherFormat format,
  }) {
    final media = MediaQuery.of(context);
    final room =
        media.size.width -
        media.padding.horizontal -
        2 * barPadding -
        days.length * gap;
    final scale = context.textScale;

    final texts = [
      for (final day in days)
        (
          day: textWidth(
            context,
            format.day(day.date, DayStyle.weekday, now: now),
            _DayTab.dayStyle(context),
          ),
          temperatures: textWidth(
            context,
            '${format.temperature(day.max)}/${format.temperature(day.min)}',
            _DayTab.temperatureStyle(context),
          ),
        ),
    ];

    final oneLine = [
      for (final text in texts)
        text.day + _DayTab.textGap + text.temperatures + 16,
    ];
    if (oneLine.sum <= room) {
      return _TabSizes(
        compact: true,
        height: 40 + 20 * scale + _DayTab.gapBelow,
        widths: _stretch(oneLine, room),
      );
    }

    final stacked = [
      for (final text in texts)
        // The least keeps cards even when some days have shorter temperatures.
        math.max(56.0, math.max(text.day, text.temperatures) + 20),
    ];
    return _TabSizes(
      compact: false,
      height: 52 + 38 * scale + _DayTab.gapBelow,
      widths: stacked.sum <= room ? _stretch(stacked, room) : stacked,
    );
  }

  static const barPadding = 10.0;
  static const gap = 10.0;

  final bool compact;
  final double height;

  /// Of each card, without the gaps between them.
  final List<double> widths;

  /// Makes them equal if the widest allows it, or else adds the same to each.
  static List<double> _stretch(List<double> widths, double room) {
    final equal = room / widths.length;
    if (widths.reduce(math.max) <= equal) {
      return List.filled(widths.length, equal);
    }
    final extra = (room - widths.sum) / widths.length;
    return [for (final width in widths) width + extra];
  }
}

extension on List<double> {
  double get sum => fold(0, (total, value) => total + value);
}

class _DayTab extends ConsumerWidget {
  const _DayTab({
    required this.day,
    required this.now,
    required this.selected,
    required this.compact,
  });

  /// Keeps the card clear of the line that marks the selected day.
  static const gapBelow = 4.0;

  /// Between the day and the temperatures, when they share a line.
  static const textGap = 8.0;

  static const _iconSize = 40.0;

  /// The icons have wide transparent edges, which these leave out.
  static const _visibleIcon = Size(_iconSize * 0.7, _iconSize * 0.56);

  static TextStyle dayStyle(BuildContext context) => Theme.of(context)
      .textTheme
      .titleSmall!
      .copyWith(color: Theme.of(context).colorScheme.onSurface);

  static TextStyle temperatureStyle(BuildContext context) =>
      dayStyle(context).copyWith(fontSize: 12, fontWeight: FontWeight.w500);

  final DayWeather day;
  final DateTime now;
  final bool selected;

  /// Whether the day and the temperatures share a line, above the icon.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formatProvider);
    final colors = context.colors;

    final name = Text(
      format.day(day.date, DayStyle.weekday, now: now),
      style: dayStyle(context),
      maxLines: 1,
    );
    final icon = SizedBox.fromSize(
      size: _visibleIcon,
      child: OverflowBox(
        maxWidth: _iconSize,
        maxHeight: _iconSize,
        child: WeatherIcon(day.sky.icon, size: _iconSize),
      ),
    );
    final temperatures = HighLow(
      max: format.temperature(day.max),
      min: format.temperature(day.min),
      style: temperatureStyle(context),
    );

    return Spoken(
      label: describeDay(day, format, now: now),
      child: AnimatedContainer(
        duration: Durations.long2,
        curve: Curves.easeIn,
        margin: const EdgeInsets.only(bottom: gapBelow),
        padding: EdgeInsets.symmetric(vertical: compact ? 6 : 8),
        decoration: BoxDecoration(
          color: selected ? colors.selectedTab : colors.tab,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children:
              compact
                  ? [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: textGap,
                      children: [name, temperatures],
                    ),
                    icon,
                  ]
                  : [name, icon, temperatures],
        ),
      ),
    );
  }
}

class _DayPage extends ConsumerWidget {
  const _DayPage(
    this.forecast, {
    required this.day,
    required this.now,
    required this.isToday,
  });

  final Forecast forecast;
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
                    HourForecast(
                      hours: day.hours,
                      now: now,
                      isNightAt: forecast.isNightAt,
                      isToday: isToday,
                    ),
                ],
              ),
            ),
          ],
          second: [
            Section(
              title: context.texts.dailyConditions,
              child: CardGrid(
                children: [
                  WindCard(conditions, title: context.texts.maxWind),
                  HumidityCard(
                    conditions,
                    title: context.texts.averageHumidity,
                  ),
                  UvCard(conditions, title: context.texts.maxUvIndex),
                  SunCard(
                    conditions,
                    now: isToday ? now : null,
                    isSouthern: forecast.city.lat < 0,
                  ),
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
      format.texts.sky(day.sky),
      // OpenWeather only writes these in English.
      if (format.texts.localeName == 'en') day.summary,
    ].where((text) => text.isNotEmpty).join('\n');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(format.day(day.date, DayStyle.long, now: now), style: text),
        Spoken(
          label: [
            format.texts.highOf(format.temperature(day.max)),
            format.texts.inSentence(
              format.texts.lowOf(format.temperature(day.min)),
            ),
          ],
          child: FittedBox(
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
                WeatherIcon(day.sky.icon, size: 69),
              ],
            ),
          ),
        ),
        Text(description, style: text.copyWith(color: context.colors.summary)),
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
