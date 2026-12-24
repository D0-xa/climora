import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/data/device_location.dart';
import 'package:climora/format/failure_text.dart';
import 'package:climora/models/city.dart';
import 'package:climora/models/forecast.dart';
import 'package:climora/state/cities.dart';
import 'package:climora/state/forecast.dart';
import 'package:climora/state/location.dart';
import 'package:climora/state/services.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';
import 'package:climora/widgets/condition_cards.dart';
import 'package:climora/widgets/current_weather.dart';
import 'package:climora/widgets/day_forecast.dart';
import 'package:climora/widgets/hour_details.dart';
import 'package:climora/widgets/hour_forecast.dart';
import 'package:climora/widgets/layout.dart';
import 'package:climora/widgets/problem_view.dart';
import 'package:climora/widgets/status_bar.dart';

/// The main screen: the weather, or why there is none.
class WeatherScreen extends ConsumerStatefulWidget {
  const WeatherScreen({super.key});

  @override
  ConsumerState<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends ConsumerState<WeatherScreen> {
  bool _askingForPermission = false;

  void _onForecastChange(ForecastState? before, ForecastState after) {
    if (after.forecast == null || after.isLoading) return;

    if (after.failure case final failure?) {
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
    switch (after.problem) {
      case LocationProblem.permissionDenied:
        _askForPermission();
      case LocationProblem.serviceOff:
        _showMessage(
          "Can't update your location",
          action: 'Turn on',
          onAction: ref.read(deviceLocationProvider).openLocationSettings,
        );
      case LocationProblem.unavailable || null:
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

  Future<void> _askForPermission() async {
    if (_askingForPermission) return;
    _askingForPermission = true;
    await showAdaptiveDialog<void>(
      context: context,
      builder:
          (context) => AlertDialog.adaptive(
            title: const Text('Grant "Climora" Location access'),
            content: const Text(
              'Your current location will be displayed and used to get weather '
              'conditions.',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  ref.read(deviceLocationProvider).openAppSettings();
                },
                child: const Text('Turn on'),
              ),
            ],
          ),
    );
    _askingForPermission = false;
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(forecastProvider, _onForecastChange)
      ..listen(locationProvider, _onLocationChange);

    final state = ref.watch(forecastProvider);
    final forecast = state.forecast;
    final spinner = Center(
      child: CircularProgressIndicator.adaptive(
        valueColor: AlwaysStoppedAnimation(context.colors.accent),
      ),
    );

    if (forecast == null) {
      return Scaffold(
        backgroundColor: context.colors.loadingBackground,
        body: SafeArea(
          child:
              state.failure != null || state.needsLocation
                  ? ProblemView(failure: state.failure)
                  : spinner,
        ),
      );
    }

    final background = skyColor(forecast.current.sky.id, dark: context.isDark);

    return Scaffold(
      backgroundColor: background,
      body: Stack(
        children: [
          StatusBarBackdrop(
            color: background,
            child: RefreshIndicator.adaptive(
              color: context.colors.accent,
              onRefresh: ref.read(forecastProvider.notifier).refresh,
              child: _WeatherPage(
                forecast,
                now: forecast.clock.local(ref.watch(nowProvider)()),
              ),
            ),
          ),
          if (state.isLoading) spinner,
        ],
      ),
    );
  }
}

class _WeatherPage extends StatelessWidget {
  const _WeatherPage(this.forecast, {required this.now});

  final Forecast forecast;

  /// The local time at the forecast's location.
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final conditions = forecast.current.conditions;
    final today = forecast.days.first;

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      primary: true,
      child: Column(
        children: [
          CurrentWeatherHeader(forecast),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.only(top: 12, bottom: 24),
            child: PaneLayout(
              first: [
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
                      SunCard(conditions, now: now),
                    ],
                  ),
                ),
                HourDetails(day: today, now: now),
                Center(
                  child: Text(
                    'OpenWeather',
                    style: TextStyle(fontSize: 12, color: context.colors.muted),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
