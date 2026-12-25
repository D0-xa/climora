import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/data/device_location.dart';
import 'package:climora/data/weather_exception.dart';
import 'package:climora/format/failure_text.dart';
import 'package:climora/models/city.dart';
import 'package:climora/models/forecast.dart';
import 'package:climora/state/cities.dart';
import 'package:climora/state/forecast.dart';
import 'package:climora/state/location.dart';
import 'package:climora/state/services.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';
import 'package:climora/widgets/air_card.dart';
import 'package:climora/widgets/alert_card.dart';
import 'package:climora/widgets/condition_cards.dart';
import 'package:climora/widgets/current_weather.dart';
import 'package:climora/widgets/day_forecast.dart';
import 'package:climora/widgets/hour_details.dart';
import 'package:climora/widgets/hour_forecast.dart';
import 'package:climora/widgets/layout.dart';
import 'package:climora/widgets/loading_weather.dart';
import 'package:climora/widgets/location_search.dart';
import 'package:climora/widgets/next_hour_card.dart';
import 'package:climora/widgets/open_weather_credit.dart';
import 'package:climora/widgets/problem_view.dart';
import 'package:climora/widgets/quiet_retry.dart';
import 'package:climora/widgets/status_bar.dart';

/// The main screen: the weather, or why there is none.
class WeatherScreen extends ConsumerStatefulWidget {
  const WeatherScreen({super.key});

  @override
  ConsumerState<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends ConsumerState<WeatherScreen> {
  bool _offeringSettings = false;

  /// The key moves the search bar along when the weather first appears. A new
  /// one would break the old one's list, which is often still closing.
  final _search = LocationSearch(key: GlobalKey());

  late final AppLifecycleListener _lifecycle;
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    // Not onResume, which also follows system dialogs that cover the app.
    _lifecycle = AppLifecycleListener(onShow: _onReturn);
    // Keeps the age of the weather, the current hour and the sun up to date.
    _clock = Timer.periodic(
      const Duration(minutes: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _clock.cancel();
    super.dispose();
  }

  void _onReturn() {
    setState(() {});
    // [QuietRetry] sees to a lost connection.
    if (ref.read(forecastProvider).failure == WeatherFailure.offline) return;
    ref.read(forecastProvider.notifier).refreshOnReturn();
  }

  Future<void> _onPull() async {
    final wasFresh = await ref.read(forecastProvider.notifier).refresh();
    if (wasFresh && mounted) _showMessage('Already up to date');
  }

  void _onForecastChange(ForecastState? before, ForecastState after) {
    if (after.forecast == null || after.isLoading) return;

    if (after.failure case final failure?) {
      // Quiet retries keep failing the same way.
      if (failure == before?.failure) return;
      _showMessage(describeFailure(failure));
      return;
    }
    final city = after.city;
    if (city != null &&
        city != before?.city &&
        !ref.read(savedCitiesProvider).any(city.isSamePlace)) {
      _offerToSave(city);
    }
  }

  void _onLocationChange(LocationState? before, LocationState after) {
    if (!after.asked) return;
    switch (after.problem) {
      case LocationProblem.permissionBlocked:
        _offerAppSettings();
      case LocationProblem.serviceOff:
        _showMessage(
          'Location is turned off on this device',
          action: 'Turn on',
          onAction: ref.read(deviceLocationProvider).openLocationSettings,
        );
      // The user has just refused, or can see that nothing was found.
      case _:
        break;
    }
  }

  void _offerToSave(City city) => _showMessage(
    'Save this location to your list?',
    action: 'Save',
    onAction: () {
      ref.read(savedCitiesProvider.notifier).add(city);
      _showMessage('Location saved');
    },
  );

  void _showMessage(String text, {String? action, VoidCallback? onAction}) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          // Snackbars with an action otherwise stay until dismissed.
          persist: false,
          action:
              action == null
                  ? null
                  : SnackBarAction(label: action, onPressed: onAction!),
        ),
      );
  }

  /// The system no longer shows its own permission dialog, so this explains
  /// where else to allow it.
  Future<void> _offerAppSettings() async {
    if (_offeringSettings) return;
    _offeringSettings = true;
    await showAdaptiveDialog<void>(
      context: context,
      builder:
          (context) => AlertDialog.adaptive(
            title: const Text('Allow location in settings'),
            content: const Text(
              'To see the weather where you are, open the app settings and allow '
              'Climora to use your location.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Not now'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  ref.read(deviceLocationProvider).openAppSettings();
                },
                child: const Text('Open settings'),
              ),
            ],
          ),
    );
    _offeringSettings = false;
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(forecastProvider, _onForecastChange)
      ..listen(locationProvider, _onLocationChange);

    final state = ref.watch(forecastProvider);
    return QuietRetry(
      active: state.failure == WeatherFailure.offline,
      child: switch (state.forecast) {
        final forecast? when !state.isLoading => _weather(forecast),
        _ => _noWeather(state),
      },
    );
  }

  /// Also while another place loads. The search bar is always there, so nobody is
  /// stuck without a location.
  Widget _noWeather(ForecastState state) => Scaffold(
    backgroundColor: context.colors.loadingBackground,
    resizeToAvoidBottomInset: false,
    body: SafeArea(
      child: Column(
        children: [
          Container(
            constraints: const BoxConstraints(maxWidth: 640),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: _search,
          ),
          Expanded(
            child: switch (state) {
              // A quiet retry, which likely goes back to the message.
              ForecastState(isLoading: true, failure: _?) => const Spinner(),
              ForecastState(isLoading: true) => const LoadingWeather(),
              ForecastState(:final failure?) => ProblemView(failure),
              ForecastState(needsLocation: true) => const LocationNeededView(),
              _ => const LoadingWeather(),
            },
          ),
        ],
      ),
    ),
  );

  Widget _weather(Forecast forecast) {
    final background = skyColor(forecast.current.sky.id, dark: context.isDark);
    final now = ref.watch(nowProvider)();

    return Scaffold(
      backgroundColor: background,
      // Only the search list over it uses the keyboard, and fits itself around it.
      resizeToAvoidBottomInset: false,
      body: StatusBarBackdrop(
        color: background,
        child: RefreshIndicator.adaptive(
          color: context.colors.accent,
          onRefresh: _onPull,
          child: _WeatherPage(
            forecast,
            search: _search,
            now: forecast.clock.local(now),
            age: now.difference(forecast.fetchedAt),
          ),
        ),
      ),
    );
  }
}

class _WeatherPage extends StatelessWidget {
  const _WeatherPage(
    this.forecast, {
    required this.search,
    required this.now,
    required this.age,
  });

  final Forecast forecast;
  final Widget search;

  /// The local time at the forecast's location.
  final DateTime now;
  final Duration age;

  @override
  Widget build(BuildContext context) {
    final conditions = forecast.current.conditions;
    final today = forecast.days.first;
    final alerts = forecast.alertsAt(now);
    final nextHour = forecast.nextHourAt(age);
    final air = forecast.airFrom(now).firstOrNull;

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      primary: true,
      child: Column(
        children: [
          CurrentWeatherHeader(forecast, search: search, age: age),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.only(top: 12, bottom: 24),
            child: PaneLayout(
              first: [
                if (alerts.isNotEmpty) AlertCard(alerts: alerts, now: now),
                if (nextHour != null) NextHourCard(nextHour),
                HourForecast(hours: today.hours, now: now),
                DayForecast(days: forecast.days, now: now),
              ],
              second: [
                Section(
                  title: 'Current conditions',
                  child: Column(
                    spacing: cardGap,
                    children: [
                      CardGrid(
                        children: [
                          WindCard(conditions),
                          HumidityCard(conditions),
                          UvCard(conditions),
                          PressureCard(conditions),
                        ],
                      ),
                      if (air != null) AirCard(air),
                      SunCard(conditions, now: now),
                    ],
                  ),
                ),
                HourDetails(day: today, now: now),
                const Center(child: OpenWeatherCredit()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
