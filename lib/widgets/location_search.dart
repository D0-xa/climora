import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/data/device_location.dart';
import 'package:climora/data/weather_exception.dart';
import 'package:climora/format/failure_text.dart';
import 'package:climora/models/city.dart';
import 'package:climora/screens/settings_screen.dart';
import 'package:climora/state/cities.dart';
import 'package:climora/state/forecast.dart';
import 'package:climora/state/location.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';

import 'layout.dart';

/// The search bar. It shows the current city, and opens into the city list.
class LocationSearch extends ConsumerStatefulWidget {
  const LocationSearch({super.key});

  @override
  ConsumerState<LocationSearch> createState() => _LocationSearchState();
}

class _LocationSearchState extends ConsumerState<LocationSearch> {
  final _controller = SearchController();

  /// Empty while the device's city is still unknown, which shows the hint.
  static String _nameIn(ForecastState state) =>
      (state.isLoading ? state.next : state.forecast?.city)?.name ?? '';

  String get _cityName => _nameIn(ref.read(forecastProvider));

  @override
  void initState() {
    super.initState();
    _controller.text = _cityName;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _pick(City? city) {
    _controller.closeView(null);
    final forecast = ref.read(forecastProvider.notifier);
    city == null ? forecast.showDeviceLocation() : forecast.show(city);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(forecastProvider.select(_nameIn), (_, _) {
      if (!_controller.isOpen) _controller.text = _cityName;
    });
    final name = ref.watch(forecastProvider.select(_nameIn));
    final dark = context.isDark;
    final sky = ref.watch(
      forecastProvider.select((s) => s.forecast?.current.sky.id ?? 800),
    );
    final skyTint = skyColor(sky, dark: dark);

    return ExcludeFocus(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final fontSize = CityName.fontSize(
            context,
            name,
            constraints.maxWidth,
          );
          return _bar(dark, skyTint, fontSize);
        },
      ),
    );
  }

  Widget _bar(bool dark, Color skyTint, double fontSize) {
    return SearchAnchor.bar(
      searchController: _controller,
      suggestionsBuilder:
          (context, controller) => [
            LocationSuggestions(query: controller.text.trim(), onPick: _pick),
          ],
      onOpen: _controller.clear,
      onClose: () => _controller.text = _cityName,
      isFullScreen: false,
      // Only seen before there is a city to name.
      barHintText: 'Search for a location',
      shrinkWrap: true,
      barLeading: Icon(
        Icons.location_on_outlined,
        color: dark ? const Color(0xffd4d4d4) : Colors.grey.shade800,
      ),
      barTrailing: [
        IconButton(
          tooltip: 'Settings',
          icon: const Icon(Icons.settings_outlined),
          color: dark ? const Color(0xffd4d4d4) : Colors.grey.shade800,
          onPressed:
              () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              ),
        ),
      ],
      // The settings button has 12 of its own around the icon, so this leaves 16
      // on both sides.
      barPadding: const WidgetStatePropertyAll(
        EdgeInsetsDirectional.only(start: 16, end: 4),
      ),
      barElevation: const WidgetStatePropertyAll(0.5),
      barBackgroundColor: WidgetStatePropertyAll(
        dark
            ? Color.lerp(skyTint, const Color(0xff002134), 0.3)
            : const Color(0xffe5f0ff),
      ),
      barTextStyle: WidgetStatePropertyAll(
        TextStyle(
          fontSize: fontSize,
          color: dark ? const Color(0xffd4d4d4) : Colors.black,
        ),
      ),
      viewBackgroundColor: Color.lerp(
        skyTint,
        dark ? Colors.black : Colors.white,
        0.4,
      ),
      viewHintText: 'Search for a location',
      // The usual one can only be hit within its 40 dp circle.
      viewLeading: BackButton(onPressed: () => _controller.closeView(null)),
      textCapitalization: TextCapitalization.words,
    );
  }
}

/// How the name of a city fits in the search bar.
abstract final class CityName {
  static const _largest = 20.0;
  static const _smallest = 15.0;

  /// Everything in the bar beside the name: the icons, the space around them,
  /// and a little for the text field's cursor.
  static const _besideName = 116.0;

  /// The largest size at which [name] fits in a bar this wide, or else the
  /// smallest one that is still easy to read.
  static double fontSize(BuildContext context, String name, double barWidth) {
    var size = _largest;
    while (size > _smallest && !_fitsAt(context, name, barWidth, size)) {
      size--;
    }
    return size;
  }

  static bool fits(BuildContext context, String name, double barWidth) =>
      _fitsAt(context, name, barWidth, _smallest);

  static bool _fitsAt(
    BuildContext context,
    String name,
    double barWidth,
    double size,
  ) {
    final style = Theme.of(context).textTheme.bodyLarge!;
    final width = textWidth(context, name, style.copyWith(fontSize: size));
    return width <= barWidth - _besideName;
  }
}

/// The device's place and the saved cities, or the results once something is
/// typed.
///
/// It watches the state itself, so the open list updates when cities change.
class LocationSuggestions extends ConsumerStatefulWidget {
  const LocationSuggestions({
    required this.query,
    required this.onPick,
    super.key,
  });

  final String query;

  /// Called with null for the device's own location.
  final ValueChanged<City?> onPick;

  @override
  ConsumerState<LocationSuggestions> createState() =>
      _LocationSuggestionsState();
}

class _LocationSuggestionsState extends ConsumerState<LocationSuggestions> {
  bool _managing = false;
  bool _locating = false;

  /// Why the last tap on the button found nothing.
  LocationProblem? _problem;

  /// The last city removed, and where it was, until something else changes.
  (City, int)? _removed;

  /// Shown while the next search loads, so the list doesn't flicker.
  List<City> _lastResults = const [];

  Future<void> _locate() async {
    // Otherwise the keyboard comes back when a dialog about the location closes.
    // If that is to open the settings, Android can lose track of it, and the app
    // goes on leaving room for a keyboard that isn't there.
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _locating = true;
      _problem = null;
    });
    await ref.read(locationProvider.notifier).locate(ask: true);
    if (!mounted) return;
    setState(() {
      _locating = false;
      _problem = ref.read(locationProvider).problem;
      // All the phone had was an old position, so the button stays.
      if (!ref.read(isLocationCurrentProvider)) {
        _problem ??= LocationProblem.unavailable;
      }
    });
  }

  void _save(City city) {
    ref.read(savedCitiesProvider.notifier).add(city);
    setState(() => _removed = null);
  }

  void _remove(City city, int index) {
    ref.read(savedCitiesProvider.notifier).remove(city);
    setState(() => _removed = (city, index));
  }

  void _undoRemove() {
    final (city, index) = _removed!;
    ref.read(savedCitiesProvider.notifier).restore(city, index);
    setState(() => _removed = null);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: widget.query.isEmpty ? _places() : _results(),
    ),
  );

  List<Widget> _places() {
    final colors = context.colors;
    final isCurrent = ref.watch(isLocationCurrentProvider);
    final deviceCity = ref.watch(deviceCityProvider);
    final saved = ref.watch(savedCitiesProvider);

    return [
      if (isCurrent)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            spacing: 8,
            children: [
              Icon(Icons.location_on_outlined, size: 18, color: colors.heading),
              Expanded(child: _heading('Current location')),
            ],
          ),
        )
      else
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: ElevatedButton.icon(
              onPressed: _locating ? null : _locate,
              label: const Text('Use current location'),
              icon:
                  _locating
                      ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator.adaptive(
                          strokeWidth: 2,
                        ),
                      )
                      : const Icon(Icons.location_searching),
              style: ElevatedButton.styleFrom(
                foregroundColor: colors.onAccent,
                backgroundColor: colors.link,
              ),
            ),
          ),
        ),
      // The main screen's messages are hidden behind the open list.
      if (_problem case final problem? when !isCurrent)
        _message(describeLocationProblem(problem)),
      if (deviceCity.value case final city?)
        _CityTile(
          city: city,
          onTap: () => widget.onPick(null),
          trailing: _saveButton(city, saved),
        )
      else if (deviceCity.hasError)
        _message(_errorText(deviceCity.error)),
      const SizedBox(height: 16),
      if (saved.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(left: 18, right: 8),
          child: Row(
            children: [
              Expanded(child: _heading('Saved locations')),
              TextButton(
                onPressed: () => setState(() => _managing = !_managing),
                style: TextButton.styleFrom(foregroundColor: colors.link),
                child: Text(_managing ? 'Done' : 'Manage'),
              ),
            ],
          ),
        ),
      for (final (i, city) in saved.indexed)
        _CityTile(
          key: ValueKey(city),
          city: city,
          onTap: () => widget.onPick(city),
          trailing:
              _managing
                  ? IconButton(
                    tooltip: 'Remove ${city.name}',
                    onPressed: () => _remove(city, i),
                    icon: const Icon(Icons.cancel_outlined),
                  )
                  : null,
        ),
      // In the list rather than a snackbar, which the open list would cover.
      if (_removed case (final city, _))
        ListTile(
          title: Text('${city.name} removed'),
          trailing: TextButton(
            onPressed: _undoRemove,
            style: TextButton.styleFrom(foregroundColor: colors.link),
            child: const Text('Undo'),
          ),
        ),
      if (deviceCity.value case final city?) ...[
        const SizedBox(height: 24),
        Text(
          [city.name, if (city.region.isNotEmpty) city.region].join(', '),
          textAlign: TextAlign.center,
        ),
        Text(
          isCurrent ? 'From your device' : 'Based on your past activity',
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.link),
        ),
      ],
    ];
  }

  List<Widget> _results() {
    final search = ref.watch(citySearchProvider(widget.query));
    if (search.hasError) return [_message(_errorText(search.error))];

    final cities = _lastResults = search.value ?? _lastResults;
    if (cities.isEmpty) {
      return [
        if (search.isLoading)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator.adaptive()),
          )
        else
          _message('No results found for "${widget.query}"'),
      ];
    }

    final saved = ref.watch(savedCitiesProvider);
    return [
      for (final city in cities)
        ListTile(
          leading: CircleAvatar(
            backgroundColor:
                context.isDark
                    ? const Color(0xff295980)
                    : const Color(0xffc7e4fc),
            child: const Icon(Icons.location_on_outlined),
          ),
          title: Text(city.name),
          subtitle: city.region.isEmpty ? null : Text(city.region),
          trailing: _saveButton(city, saved),
          contentPadding: const EdgeInsets.only(left: 16, right: 10),
          onTap: () => widget.onPick(city),
        ),
    ];
  }

  Widget? _saveButton(City city, List<City> saved) =>
      saved.any(city.isSamePlace)
          ? null
          : TextButton(
            onPressed: () => _save(city),
            style: TextButton.styleFrom(foregroundColor: context.colors.link),
            child: const Text('Save'),
          );

  Widget _heading(String text) =>
      Text(text, style: TextStyle(fontSize: 16, color: context.colors.heading));

  Widget _message(String text) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(text, textAlign: TextAlign.center),
  );

  static String _errorText(Object? error) => describeFailure(
    error is WeatherException ? error.failure : WeatherFailure.server,
  );
}

class _CityTile extends ConsumerWidget {
  const _CityTile({
    required this.city,
    required this.onTap,
    this.trailing,
    super.key,
  });

  final City city;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weather = ref.watch(cityWeatherProvider(city));
    final format = ref.watch(formatProvider);
    final data = weather.value;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: context.colors.avatar,
        backgroundImage:
            data == null ? null : AssetImage(weatherIcon(data.sky.icon)),
      ),
      title: Text(city.name),
      subtitle: Text(
        data != null
            ? '${format.temperature(data.temp)} • ${data.sky.description}'
            : weather.hasError
            ? 'Weather unavailable'
            : 'Loading…',
      ),
      trailing: trailing,
      contentPadding: const EdgeInsets.only(left: 16, right: 10),
      onTap: onTap,
    );
  }
}
