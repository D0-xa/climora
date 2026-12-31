# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Climora is a Flutter weather app for Android and iOS, backed by the OpenWeather API through a small proxy.

## Commands

```bash
flutter pub get
flutter run                                   # debug, same as F5 in VS Code; add --profile for profile mode
flutter analyze
flutter test                                  # all tests
flutter test test/state/forecast_test.dart    # one file
flutter test --plain-name "<test name>"       # one test by name
```

- **`.env` is required.** It is gitignored but declared as an asset in `pubspec.yaml`, so builds need it to exist at the repo root. It holds `PROXY_URL`, the address of the proxy. Everything in it ships inside the app, so never put a key or another secret there.
- **Tests fake the outside world with `FakeWorld`** (`test/support/fakes.dart`): API, location, storage and clock. `tester.pumpClimora(world)` starts the real app against it. Never call the real API from a test.
- **The proxy** (`tools/proxy`) has its own tests: `npm test` in that folder. Only deploy it, or change its secrets, when the user asks.
- GitHub Actions runs the analyzer and both sets of tests on pushes to `main` and on pull requests.
- `flutter analyze` should report no issues.
- `flutter pub get` also turns `lib/l10n/*.arb` into the class `AppText`, which isn't in git. After changing a text, run `flutter gen-l10n`.
- **Import `package:material_ui/material_ui.dart`,** never `package:flutter/material.dart`. The two define separate types, so mixing them breaks theme and `Scaffold` lookups. Check that a new dependency has migrated before adding it.

## Working practices

- Work on a branch and make small commits with a prefix (`feat:`, `fix:`, `build:`, `test:`, `docs:`, `chore:`).
- Write tests alongside each change, and add user-visible changes to `CHANGELOG.md` under Unreleased.
- Comment public classes and non-obvious logic with why, not what.
- **Versions** are `major.minor.patch+build` in `pubspec.yaml`. Raise the build number for every release; it can never go down, or Android refuses the update.
- **The build number must stay above 2003.** The installed 1.0.0 release was built with `--split-per-abi`, which adds 2000 to the build number on arm64. Avoid that flag, or pass `-P force-version-code-ignoring-abi=true` with it.
- Release builds are still signed with this computer's debug key (`~/.android/debug.keystore`). An APK signed with another key cannot install over the existing app.

## Architecture

State is managed with Riverpod 3, without code generation. There are no mutable globals; keep it that way.

### Layers

- `lib/data/`: the outside world. `OpenWeatherApi` (HTTP) → `weather_parser.dart` (JSON to models) → `WeatherRepository`. Also `DeviceLocation` (geolocator), `SettingsStore` (Hive), `FeedbackApi`, `pickScreenshot`, `Notifications` and `WatchFiles`.
- `lib/background/`: the check that Android runs while the app is closed.
- `lib/models/`: immutable models holding **raw metric values** (°C, m/s, hPa, mm).
- `lib/state/`: the providers. `services.dart` holds everything tests override.
- `lib/l10n/`: every text, in five languages.
- `lib/format/`: raw values to text, in the user's language. `WeatherFormat` also formats times, because the user can choose a 12-hour or 24-hour clock. `lib/theme/`: colours and weather pictures.
- `lib/screens/` and `lib/widgets/`: UI. These never call `lib/data/` directly, except for its enums and exceptions.

### Flow

`main.dart` opens the Hive box, loads `.env` and overrides `settingsStoreProvider`. `WeatherScreen` watches `forecastProvider` and shows the weather, or the search bar above `LoadingWeather`, `ProblemView` or `LocationNeededView`. `ForecastScreen` (one tab per day) reads the same provider, so it only takes an index. It then keeps to that date, because the days move up by one after midnight.

- **`ForecastNotifier`** owns what is on screen. It keeps the old forecast while loading and after a failure, ignores answers to outdated requests, and skips a refresh while the data is under 10 minutes old and from the same hour. Failures are never treated as fresh.
- **It opens with the saved forecast,** without the hours and days that have passed, for up to 24 hours. Only weather for the device's location is saved, or for a picked city while the device can't be located, so that decides what the next launch opens with.
- **A slow location doesn't hold up the weather.** After 1 second (`patience`) it loads the last position, and `_follow` corrects it if the device turns out to be elsewhere.
- **While another place loads,** `LoadingWeather` replaces the old weather, and `ForecastState.next` is the city whose name the search bar shows.
- **`LocationNotifier`** only reports a `LocationProblem`; `WeatherScreen` listens and shows the dialog or snackbar, but only if the user `asked`. Pass `ask: true` only from a button for it: it lets the system open its own dialogs. Everything else must stay silent.
- **Coming back to the app refreshes** (`refreshOnReturn`), under the same freshness rule. There is no timer for it while the app stays open.
- **New weather must not jolt the page.** `SoftChange` fades each card from a picture of its last frame, so the card keeps its state. `Unfold` makes room for cards that come and go, and scrolls along if they are above what the user is looking at. Wrap new cards on the main screen in them. `ForecastState.isUpdating` shows "Updating…", but not for quiet retries.
- **It retries by itself while offline** (`QuietRetry` and `retryQuietly`), also with older weather on screen, slowing to every 30 seconds and pausing in the background. With nothing on screen, a retry that takes over 300 ms shows a spinner (`isLoading` with `failure` still set). Only for `WeatherFailure.offline`: requests that get through count towards the quota. It reuses the last position to save battery, and looks for the device once something has loaded.
- **There is one `LocationSearch`,** which a `GlobalKey` moves between the two layouts. Creating a second one breaks the list that is still closing.
- **Location may be approximate,** so it can jump about 2 km without the device moving. `City.isNear` allows for that. Android also slows down requests for a new approximate position, often past the 15-second limit, so `DeviceLocation` uses the last known one when it is under 10 minutes old. It asks both Google's service and Android itself, because Google's can have none for the app while Android does.
- **A location is only "current" for 10 minutes** after the phone measured it (`isLocationCurrentProvider`). Then the search list offers the button again.
- **Weather is never loaded twice.** `ForecastNotifier` remembers every place it loaded, for as long as that is fresh, so going back makes no request. `WeatherRepository` joins equal requests that are underway, and looks up the name of a place once. `test/state` counts the requests, so add a test there with anything new that makes them.
- **Saved cities load only while the search list is open,** one `cityWeatherProvider` per city, kept for 10 minutes. It uses the main screen's weather if it can.
- **Search waits 300 ms.** Each keystroke replaces `citySearchProvider`, which cancels the previous wait.
- **Riverpod's automatic retry is turned off** in `main.dart`, because retries count towards the API quota. Tests must pass the same `retry`.

### The proxy

The app talks only to a Cloudflare Worker (`tools/proxy`), which adds the OpenWeather key and passes feedback on to a Google Apps Script (`tools/feedback`). Both secrets live at Cloudflare.

- **It answers only the requests in its `ROUTES`,** and sets units and limits itself. A new OpenWeather request has to be added there and deployed before an app that uses it is released. Installed versions keep using the old ones, so don't remove or change those.
- **It keeps no logs,** because they would hold people's locations, and `PrivacyScreen` says so.
- **Its rate limit is per internet address,** which many people on a mobile network share. Keep it high.
- **It doesn't cache.** `Forecast.nextHourAt` counts from when the forecast was fetched, so an older answer would be wrong.
- **Screenshots are redrawn** by `prepareScreenshot` before they are sent, which removes details such as where a photo was taken. Never send a picked file as it is.

### Notifications

Android only. `scheduleChecks` has WorkManager run `WeatherCheck` about every 30 minutes, without the app and sometimes alongside it. The phone decides what is worth a notification; no server is involved.

- **The check must never open the Hive box,** because two isolates can't share one. The app leaves what it needs in `Watch` (`NotificationChoicesNotifier.sync`), and the check keeps its own `WatchMemory`. Each file has one writer.
- **One Call requests are shared by everyone** (1,000 a day), so the check looks once an hour, and not within an hour of the app loading the same place (`Watch.savedAt`). In between, it only looks for rain if the ordinary hourly forecast, which is on another plan, gives it a chance of 20%. That forecast alone isn't enough: on 2026-12-31 it missed the rain in 4 of 13 cities where the minutes had some.
- **It is about the place the app opens with,** or where the phone is with "Follow my location". That needs `ACCESS_BACKGROUND_LOCATION`, which Google Play reviews. Explain it before asking.
- **An alert is known by `WeatherAlert.id`** (event and sender), because agencies keep changing the text and times. One that the app has shown is not announced, and neither is a new version of one.
- **Rain is only known once it was announced, or the app has shown it** (`wetUntil` in both files). Rain that a check merely saw, such as at night, is still news. So is rain that is already falling, because checks come too rarely to always catch it before it starts. The first check after 7:00 looks at the minutes again, because one at night kept quiet about them.
- **A switch is only on if the phone's settings allow it too** (`notificationAccessProvider`).
- **Tapping one** goes through `WeatherScreen._onNotification`, which waits for the weather there before opening the alerts.
- **To run the check now,** turn all its switches off and one on again: a new schedule starts with a check. For alerts, it only asks for anything if the app loaded the weather over 55 minutes ago. `adb shell cmd jobscheduler run` doesn't work, because WorkManager won't run it early. In a debug build, `adb shell run-as com.emmanuel.climora cat files/watch_memory.json` shows when it last ran and what it found.

### OpenWeather details

The proxy asks for metric units, and `WeatherFormat` converts, so changing units never refetches. Things the docs don't make obvious, checked against the live API on 2026-12-24:

- Anything that isn't happening is left out of a response (rain, snow, gusts), so read fields as optional.
- In polar day or night, `current` has no `sunrise` or `sunset`, but `daily` sends `0`.
- Rain and snow are always in mm, whatever the units. `daily.rain` is a number, but hourly is `{"1h": x}`.
- One Call `hourly` starts at the current hour (48 hours). `forecast/hourly` starts at the **next** hour (96 hours). They are merged by timestamp and grouped by local date, never by position.
- Only One Call has to succeed. Without the hourly endpoint, later days have empty `hours`, which the UI checks.
- `alerts` is also left out when there are none. There is no severity, some alerts have no text, and some are in the local language. Agencies split one alert into parts, so `parseAlerts` joins those. A bad alert is skipped and never fails the forecast.
- `minutely` is left out for many places (11 of 38 checked, such as Manila and Honolulu). It has 60 amounts in mm per hour, without saying whether they are rain or snow, so `_kindOf` takes that from the current weather and the next hours.
- `air_pollution/forecast` (96 hours, from the current hour) doesn't say which pollutant decides the level. `Pollutant` holds OpenWeather's published limits, which gave the same level for all 1,920 hours checked in 20 places on 2026-12-25.
- Geocoding returns `[]` for remote places, and lists some places twice.
- `WeatherException.detail` must never include the request URL, because it holds the location.

### Alerts

`Forecast.alerts` includes those that are over, because time passes while the app is open or offline. Always read them with `alertsAt(now)`. Don't add a "no alerts" message or colours for severity: not every country's alerts arrive, so either could wrongly reassure people.

### The next hour

`Forecast.nextHourAt(age)` works by the forecast's age, not by times, because `minutely` starts when the forecast was fetched and the phone's clock may be off. `NextHourCard` is only shown when there is rain or snow: no card means dry, not known, or too old.

### Air quality

It is optional: if it fails, or takes over 2 seconds longer than the weather, its card is left out. Read it with `Forecast.airFrom(now)`, which starts at the current hour. The level is on OpenWeather's own scale from 1 to 5, so always show its word with the number. `adviceFor` follows the British government's advice; don't make it more reassuring than its source.

On the page, a slice of `AirWheel` is as full as its worst pollutant is through that level (`progressAt`), so fuller always means dirtier. OpenWeather gives the last level no end; it counts as full at twice where it starts. `air_icons.dart` draws the icons in code, on a 24 by 24 grid.

`AirScale` plays its shake once per level, when it is first on screen. `ShardKick` is the motion as a function of time, so change its numbers there.

### Time

`PlaceClock` converts to the wall-clock time at the forecast's location. The resulting `DateTime`s are flagged as UTC but hold local time, so compare them only with `forecast.clock.local(now)`, never with `DateTime.now()`.

### Day and night

`daylightProvider` decides between the light and the dark theme, from the sun times of the place on screen. The user has no say in it. `Forecast.isNightAt` uses the sun times of every day in the forecast, so the theme changes on time without a refresh or a connection. While another place loads, the old one's theme stays. Without any forecast, it follows the phone.

`setLaunchTheme` has Android 12 and later keep the mode for the next launch screen, which is drawn before the app runs. Android then also reports that mode as the phone's, so it is given up again when there is no forecast.

OpenWeather's `d` and `n` icon codes are from when it was fetched, and wrong where the sun stays up or down all day (McMurdo and Tromsø on 2026-12-26). So give `WeatherIcon` its `night` where the time is known.

`MyApp` fades the whole app with `SoftChange`, slower if the sun sets while someone is looking. `Stars` never stop moving, like `Snowfall`: both are a `SkyMotion`. In tests, `nightJson` gives a place where it is dark.

### App icon

A cloud that is also a C, drawn as vectors: `ic_launcher_background`, `_foreground` and `_monochrome` (Android's themed icons) in `res/drawable` have the sun, and in `res/drawable-night` the moon. Whether the home screen uses the night ones is up to the phone, so the sun has to look good in both modes. In the themed one only transparency counts, because Android sets the colour. The pictures in `mipmap-*`, for the Play Store and in the iOS `AppIcon` are copies of the one with the sun. `ic_notification` is the same cloud with a bolder sun, because it is shown very small.

### Languages

English, French, German, Portuguese (Brazil) and Spanish. `textsProvider` holds the texts in the language of the app: the one chosen in the settings, or else the first of the phone's languages that it has, or English. Widgets use `context.texts`.

- **Every new text goes into all five `.arb` files.** `test/l10n/translations_test.dart` fails otherwise, and `test/screens/languages_test.dart` checks that every screen fits in each language.
- **Models have no words in them.** `names.dart` turns enums, conditions, cities and advice into text, and `WeatherFormat` everything with a number, date or unit. Dates need `loadDates` first.
- **The descriptions of the weather are our own,** by OpenWeather's condition number, so they work offline and in every language. In English they are OpenWeather's words. An unknown number shows OpenWeather's text.
- **Weather and air quality words follow the official services** (Météo-France and ATMO, DWD and UBA, AEMET and MITECO, INMET and MMA), and quoted Android buttons follow Android's own translations. `DeviceLocation.alwaysOption` asks the phone what "Allow all the time" is called there, because its language can differ from the app's.
- **Not translated:** alerts, which are the agency's words; `day.summary`, which is only shown in English; and OpenWeather's credit, because the licence sets its wording. The kind of feedback is translated on screen, but sent in English.
- **`City.name` is always OpenWeather's usual name,** which is what tells places apart. Show `texts.city(city)`, which uses `City.names`. Those are null for a city saved by a version without them, and `addNames` then looks them up once.
- Import localization delegates from `material_ui`, not from `flutter_localizations` or `AppText.localizationsDelegates`.

### Persistence

One Hive box (the `hive_ce` package), `climora`, read and written only by `SettingsStore`: `units` (a map, or a single word from before units were separate), `clock`, `language`, `cities` (list of maps), `notifications`, `lastPosition` and `forecast` (OpenWeather's JSON as text, parsed again on launch). Versions up to 1.1.0 used a box called `weather`, which is ignored.

### UI conventions

- **Settings pages** are built from `widgets/settings_group.dart`. `PrivacyScreen` describes what the app sends and saves, so update it with any code that changes that.
- **`OpenWeatherCredit` has to stay visible in the app.** OpenWeather's licence requires its wording, logo and link.
- **Colours** come from `context.colors` (`ClimoraColors`, a theme extension) and brightness from `context.isDark`. Don't hard-code a light/dark ternary for a colour used more than once.
- **Roboto is bundled** (`assets/fonts`) in regular, medium and bold. Any other weight falls back to the nearest of these.
- **Layout** lives in `widgets/layout.dart`: `PaneLayout` (two panes from 840 dp), `CardGrid`, `Section` and `WeatherCard`. Let content set heights. Don't add fixed aspect ratios, text-size caps or screen-width checks inside widgets.
- **Status and navigation bar:** `SystemBarStyle` wraps the whole app and sets the colour of the icons and buttons. `SystemBarBackdrop` fades in a blur and tint behind both bars while there is more of the page in that direction. Wrap every page that scrolls in it, with `hasAppBar` if it has one, as `SettingsPage` does. Don't wrap it in an `Opacity`: a `BackdropFilter` inside one can't see what is behind it.
- `CardGrid` rows use `IntrinsicHeight`, so its children can't contain a `LayoutBuilder`.
- **`test/screens/layout_test.dart`** fails on any overflow, from 320 to 1280 dp and 0.8x to 2x text. Extend it when adding a screen.
- `Reveal` animates a gauge from its last value to the new one, and waits until it is on screen. It keeps the last value in its state, so don't give a card a key that changes with its data. `ForecastScreen` uses one page for all days for the same reason, so a swipe changes the day on it instead of sliding pages.
- **`Spoken`** gives a card, hour or row one sentence for screen readers. Use it for anything new that is made of several texts and pictures. `test/screens/accessibility_test.dart` and `test/theme/contrast_test.dart` check labels, button sizes and colours.
- **`Snowfall`, `Stars` and `LoadingWeather` never stop moving,** so `pumpAndSettle` hangs on them. Pass `settle: false` to `pumpClimora`. They stay still if animations are turned off.
- Show weather icons with `WeatherIcon`, never `Image.asset`: without a fixed size they take up no space until decoded, and the cards jump. It also recolours the dark grey parts in the dark theme, and `moon.dart` draws the same craters on the moon there and in the sun card. They are named by OpenWeather icon code; `weatherIcon` drops the day/night suffix for codes that have only one image.
