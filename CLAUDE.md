# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Climora is a Flutter weather app for Android and iOS, backed by the OpenWeather API.

## Commands

```bash
flutter pub get
flutter run                                   # debug, same as F5 in VS Code; add --profile for profile mode
flutter analyze
flutter test                                  # all tests
flutter test test/services/utilities_test.dart   # one file
flutter test --plain-name "<test name>"       # one test by name
```

- **`.env` is required.** It is gitignored but declared as an asset in `pubspec.yaml`, so builds need it to exist at the repo root. It holds one key: `API_KEY=<OpenWeather key>`.
- **Tests must set the globals they rely on.** Widgets and formatters read `late` globals (see below), so set them in `setUp`; `test/screens/forecast_screen_test.dart` shows how.
- `flutter analyze` should report no issues.
- **Import `package:material_ui/material_ui.dart`,** never `package:flutter/material.dart`. The two define separate types, so mixing them breaks theme and `Scaffold` lookups. Check that a new dependency has migrated before adding it.

## Working practices

- Work on a branch and make small commits with a prefix (`feat:`, `fix:`, `build:`, `test:`, `docs:`, `chore:`).
- Write tests alongside each change, and add user-visible changes to `CHANGELOG.md` under Unreleased.
- Comment public classes and non-obvious logic with why, not what.
- **Versions** are `major.minor.patch+build` in `pubspec.yaml`. Raise the build number for every release; it can never go down, or Android refuses the update.
- **The build number must stay above 2003.** The installed 1.0.0 release was built with `--split-per-abi`, which adds 2000 to the build number on arm64. Avoid that flag, or pass `-P force-version-code-ignoring-abi=true` with it.
- Release builds are still signed with this computer's debug key (`~/.android/debug.keystore`). An APK signed with another key cannot install over the existing app.

## Architecture

### Flow

`main.dart` (Hive and dotenv setup, themes) → `LoadingScreen` → `WeatherScreen` → `ForecastScreen` (8-day tabs, opened from `DayForecast`).

`LoadingScreen` listens for connectivity, creates the single `WeatherService`, runs the first fetch and passes the service to `WeatherScreen`. `WeatherScreen` then assigns `weatherService.ctx`, because `LocationService` needs a live context to show its dialog and snackbar.

### State is library-level globals

There is no state management package. Shared state lives in top-level mutable variables, many of them `late`, so initialization order matters:

- `services/utilities.dart`: `darkMode`, `fontScale` and `deviceWidth` are set in `MyApp.build`. `kTimezone`, `kOffset` and `kUnit` are set during a weather fetch, and the formatters depend on them. `pressureLevel` is a side effect of `formatPressure` and is read by `PressureCondition`.
- `services/weather.dart`: `savedWeather`, `myLocWeather`, the undo-delete slots (`dIndex`, `dLoc`, `dCity`) and `nullify`, which forces the next update to refetch.
- `services/location.dart`: `serviceActive`.

Changing a global does not rebuild anything. In the search view, `Forecast.refreshSuggestions` forces a rebuild by appending and removing `@` in the search text.

### Data pipeline (`services/weather.dart`)

`WeatherService.updateWeatherData` fetches, then builds one immutable `Weather` object (`services/models.dart`).

- **Values are formatted at fetch time.** Models mostly hold display strings, asset paths and colors rather than raw numbers. Changing units therefore means refetching, not reformatting in widgets.
- **Refetching is throttled.** The method returns with the old `weatherData` unless the coordinates changed (to 4 decimals), the unit changed, `nullify` is set, more than 10 minutes have passed, or it is within the first 5 minutes of the hour.
- **Two forecast sources are merged.** One Call (`data/3.0/onecall`) supplies current, daily and today's hourly data. The hourly endpoint (`data/2.5/forecast/hourly`) supplies hourly data for the first 4 days only, so `DailyForecast.hourly` and `.details` are null from index 4 on. `ForecastScreen` guards this with `i < 4`.
- **`NetworkingService.fetchData` never throws.** It returns `{'error': ...}` on failure. Geocoding endpoints return a `List` on success, so callers check the runtime type.
- **Outcomes are reported through `Weather.queryState`:** `invalid` (no coordinates), `error` (a request failed, including any saved city) or `success`. The nullable `Weather` fields are only populated on `success`.

### Persistence

A single Hive box, `weather`, stores plain maps with no type adapters:

- `unit`: `'metric'` or `'imperial'`
- `saved`: list of `{id, lat, lon}`, where `id` is the city name
- `lastloc`: `{lat, lon}`, the fallback when geolocation fails

`SettingsDialog` writes `unit` directly to the box. When it closes, `Forecast` calls `hasUnitChanged()` to decide whether to refetch.

### UI conventions

- **Light and dark variants are `[light, dark]` pairs** for background colors, header images and wind illustrations, indexed with `darkMode ? 1 : 0`. Other colors are inline `darkMode ? ... : ...` ternaries.
- Layouts adapt using the `deviceWidth` and `fontScale` globals. Check changes at large font scales and narrow widths.
- Weather icons are named by OpenWeather icon code; `getIconImage` drops the day/night suffix for codes that have only one image.
- The wind, humidity and UV cards (`*_condition.dart`) are shared by `WeatherScreen` and `ForecastScreen`; the pressure card is only on `WeatherScreen`. The shared cards animate on first visibility and use `vKey` to keep `VisibilityDetector` keys unique: `-1` means the main screen, otherwise it is the day index.
