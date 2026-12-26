import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/data/device_location.dart';
import 'package:climora/data/weather_exception.dart';
import 'package:climora/format/names.dart';
import 'package:climora/l10n/l10n.dart';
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

  /// What was typed. Closing the list puts the city's name in the bar, which is
  /// not something to search for while the list is still fading.
  String _query = '';
  bool _isClosing = false;

  /// Empty while the device's city is still unknown, which shows the hint.
  String _nameIn(ForecastState state) =>
      switch (state.isLoading ? state.next : state.forecast?.city) {
        final city? => ref.read(textsProvider).city(city),
        null => '',
      };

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
    void update() {
      if (!_controller.isOpen) _controller.text = _cityName;
    }

    ref
      ..listen(forecastProvider.select(_nameIn), (_, _) => update())
      ..listen(textsProvider, (_, _) => update())
      ..watch(textsProvider);
    final name = ref.watch(forecastProvider.select(_nameIn));
    final dark = context.isDark;
    final sky = ref.watch(
      forecastProvider.select((s) => s.forecast?.current.sky.id ?? 800),
    );
    final skyTint = skyColor(sky, dark: dark);

    return ExcludeFocus(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final fontSize = _nameSize(context, name, constraints.maxWidth);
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
            LocationSuggestions(
              query:
                  _isClosing ? _query : _query = controller.text.trim(),
              onPick: _pick,
            ),
          ],
      onOpen: () {
        _isClosing = false;
        _controller.clear();
      },
      onClose: () {
        _isClosing = true;
        _controller.text = _cityName;
      },
      isFullScreen: false,
      // Only seen before there is a city to name.
      barHintText: context.texts.searchHint,
      shrinkWrap: true,
      barLeading: Icon(
        Icons.location_on_outlined,
        color: dark ? const Color(0xffd4d4d4) : Colors.grey.shade800,
      ),
      barTrailing: [
        IconButton(
          tooltip: context.texts.settings,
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
      viewHintText: context.texts.searchHint,
      // The usual one can only be hit within its 40 dp circle.
      viewLeading: BackButton(onPressed: () => _controller.closeView(null)),
      textCapitalization: TextCapitalization.words,
    );
  }
}

/// The text size at which [name] fits in a search bar this wide, or else the
/// smallest one that is still easy to read. The rest can be scrolled to.
double _nameSize(BuildContext context, String name, double barWidth) {
  const largest = 20.0;
  const smallest = 15.0;
  // The icons, the space around them, and a little for the text field's cursor.
  const besideName = 116.0;

  final style = Theme.of(context).textTheme.bodyLarge!;
  var size = largest;
  while (size > smallest &&
      textWidth(context, name, style.copyWith(fontSize: size)) >
          barWidth - besideName) {
    size--;
  }
  return size;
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

  @override
  void initState() {
    super.initState();
    // A provider can't change while widgets are being built.
    Future.microtask(() {
      if (mounted) ref.read(savedCitiesProvider.notifier).addNames();
    });
  }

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
    final texts = context.texts;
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
              Expanded(child: _heading(context.texts.currentLocation)),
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
              label: Text(texts.useCurrentLocation),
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
        _message(texts.locationProblem(problem)),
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
              Expanded(child: _heading(texts.savedLocations)),
              TextButton(
                onPressed: () => setState(() => _managing = !_managing),
                style: TextButton.styleFrom(foregroundColor: colors.link),
                child: Text(_managing ? texts.done : texts.manage),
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
                    tooltip: texts.removeCity(texts.city(city)),
                    onPressed: () => _remove(city, i),
                    icon: const Icon(Icons.cancel_outlined),
                  )
                  : null,
        ),
      // In the list rather than a snackbar, which the open list would cover.
      if (_removed case (final city, _))
        ListTile(
          title: Text(texts.cityRemoved(texts.city(city))),
          trailing: TextButton(
            onPressed: _undoRemove,
            style: TextButton.styleFrom(foregroundColor: colors.link),
            child: Text(texts.undo),
          ),
        ),
      if (deviceCity.value case final city?) ...[
        const SizedBox(height: 24),
        Text(
          [texts.city(city), if (city.region.isNotEmpty) city.region].join(', '),
          textAlign: TextAlign.center,
        ),
        Text(
          isCurrent ? texts.fromDevice : texts.fromPastActivity,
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
          _message(context.texts.noResults(widget.query)),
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
          title: Text(context.texts.city(city)),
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
            child: Text(context.texts.save),
          );

  Widget _heading(String text) =>
      Text(text, style: TextStyle(fontSize: 16, color: context.colors.heading));

  Widget _message(String text) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(text, textAlign: TextAlign.center),
  );

  String _errorText(Object? error) => context.texts.failure(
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
      title: Text(context.texts.city(city)),
      subtitle: Text(
        data != null
            ? '${format.temperature(data.temp)} • ${format.texts.sky(data.sky)}'
            : weather.hasError
            ? context.texts.weatherUnavailable
            : context.texts.loading,
      ),
      trailing: trailing,
      contentPadding: const EdgeInsets.only(left: 16, right: 10),
      onTap: onTap,
    );
  }
}
