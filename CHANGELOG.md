# Changelog

All notable changes to Climora are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Changed

- Moved from Flutter's built-in Material library to the `material_ui` package.
- Upgraded `google_fonts` to 9.0, which uses `material_ui`.
- Upgraded the Android build to Gradle 9.5, Android Gradle plugin 9.3 and
  Kotlin 2.4.
- Weather data now comes from the OpenWeather Pro API host.
- The iOS bundle ID is now `com.emmanuel.climora`, matching Android.

### Fixed

- The 8-day tabs showed the high temperature twice instead of high and low.
- The location permission dialog used the app's old name, "Climax".
- iOS had no location usage description, so it could not ask for permission.
- Opening the settings dialog logged errors, and the unit options showed no tap
  ripple.
- Changing the temperature unit did not refresh the weather unless the unit
  section was collapsed before closing settings.

## [1.0.0] - 2025-10-27

- First release.
