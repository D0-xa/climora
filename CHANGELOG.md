# Changelog

All notable changes to Climora are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- French, German, Portuguese (Brazil) and Spanish, next to English. The app follows
  the phone, or you can choose a language in the settings. That includes
  notifications, dates, numbers and the names of cities, also of those you saved.
- Notifications for new weather alerts, and for rain or snow that starts within the
  hour or has just started. Both are off until you turn them on in the settings.
  They can follow your location while the app is closed, if you allow it. Android
  only.
- New weather fades in instead of jumping onto the screen. Cards that come or go
  make room gradually, and the page stays where you have scrolled to. "Updating…"
  shows when newer weather is on its way, and a message says when it is there.
- Air quality now, with what is behind it and advice. Tap it for the next 24 hours
  and a wheel that shows which pollutants are at which level.
- A card that says when rain or snow starts or stops within the next hour, in
  places where OpenWeather has a forecast for every minute.
- Weather alerts from national weather agencies, with a card on the main screen
  and a page with their full text. Links in the text can be tapped.
- Tablet and landscape layouts. The app is no longer locked to portrait.
- Search results and the main screen show each place's state and country.
- Swipe left or right to change the day in the daily forecast.
- Falling snow when it is snowing, instead of the picture for rain.
- Grey shapes show where the weather will be while a place loads.
- Screen readers read each card, hour and day as one sentence.
- A settings page. Choose the units for temperature, wind, pressure and
  precipitation separately, and 12-hour or 24-hour time.
- A form to send feedback, with a screenshot if you like, and a page about privacy.
- The app opens with the last forecast at once, also offline, and updates it.
  Weather older than 10 minutes shows its age.
- A first screen that explains what your location is for. You can search for a
  city instead, and the app opens with it next time.
- Separate messages for no connection, a slow or failing weather service, a
  rejected API key and too many requests.

### Changed

- A new app icon: a cloud that is also a C, with the sun, or with the moon in dark
  mode on phones that support it. It also has a version for Android's themed icons,
  and notifications show the same cloud.
- Pages blur behind the navigation bar, with gestures or buttons, as they already did
  behind the status bar.
- The app gets its weather through a small server of its own, so the OpenWeather key
  is no longer inside the app, and OpenWeather can't see your IP address.
- The app is light by day and dark by night in the city on screen, instead of
  following the phone. It changes at sunrise and sunset by itself, also offline.
  From Android 12, the launch screen matches.
- Stars come out on clear nights, and the moon has craters and its real phase.
- The moon and the snowflake are easier to see on dark cards.
- Android lets you share an approximate location instead of a precise one. The app
  no longer declares background location, which it never used.
- Long city names shrink to fit the search bar.
- Some text in light mode is darker, so it is easier to read.
- Times follow the phone's 12-hour or 24-hour setting, unless you choose one.
- The credit to OpenWeather has their logo and links to their website.
- Removed the placeholder account, with its name, email and photo.
- While offline, the app retries by itself without contacting unrelated websites.
- The app only asks for your location when you tap a button for it, no longer on
  every launch and refresh.
- Coming back to the app refreshes weather that is out of date.
- Pulling to refresh says so when the weather is already up to date.
- If finding your location takes more than a second, the weather where you last
  were loads first.
- Rebuilt the layout to fit any screen and text size. Most phones now show the
  condition cards in two columns.
- Changing the temperature unit is instant and works offline.
- Saved cities load when the search list opens, so a refresh makes 2 or 3
  requests instead of up to 13 with 8 saved cities.
- Search waits until typing stops, and shows up to 5 places.
- Redrew the sunrise and sunset card, with a sun by day and a moon by night.
  Days other than today start with the moon at midnight. On wide cards, the
  times sit under the points where the sun crosses the horizon. Its colours
  run from indigo at midnight through peach at the horizon to orange at noon,
  dissolve like mist at both ends, and show faintly on other days.
- The pressure gauge covers 950 to 1050 mbar, so everyday changes show.
- Gauges animate from their last value to the new one, also when you switch
  between days, and wait until they are on screen.
- More space between hours and between the day tabs, which are also smaller.
  In landscape the tabs fill the width and take up less height.
- Icons in the 8-day forecast line up two thirds of the way across, and make way
  for long dates and large text.
- Saved cities and the chosen unit are stored in a new format, so they reset
  once with this update.
- State is now managed with Riverpod.
- Moved from Flutter's built-in Material library to the `material_ui` package.
- The Roboto font ships with the app instead of being downloaded on the first
  launch. Buttons, day tabs and the large temperatures are now slightly bolder.
- Replaced the abandoned `hive` package with `hive_ce`, which reads the same files.
- The profile picture takes far less memory.
- Upgraded the Android build to Gradle 9.5, Android Gradle plugin 9.3 and
  Kotlin 2.4.
- Weather data now comes from the OpenWeather Pro API host.
- The iOS bundle ID is now `com.emmanuel.climora`, matching Android.

### Fixed

- The app no longer loads weather it already has, such as when you go back to a city
  within 10 minutes, pull to refresh during an update, or open the search list.
- When loading failed on the way back to your location, everything was requested
  twice.
- The explanation of "Follow my location" names Android's option as your phone does,
  also if the app is in another language.
- Closing the search list no longer looks up the city you were already on.
- With only an approximate location shared, finding it often took 15 seconds and
  then failed. The app now starts with the position the phone already has. If that
  fails too, the search list says so.
- Without access to your location, the app was stuck on "Try again".
- The message about location access could not be dismissed without opening the
  settings.
- After opening the settings from the search list, the bottom of the page could stay
  blank, as if the keyboard were still open.
- When the connection came back, the weather appeared without any sign of loading.
- Scrolled content showed through the clock and status icons. It now blurs away
  before reaching them, and the icons always suit the background.
- One saved city failing to load made the whole refresh fail, and trying again
  did nothing for 10 minutes.
- Loading never finished for places without a name, without a sunrise or
  sunset, or on a stalled connection.
- Snow was left out of precipitation amounts.
- Hourly forecasts were a day off when checked between 23:00 and midnight.
- Search results without a state all showed the first result's name, some places
  appeared twice, and characters such as `&` broke the search.
- Saved cities with the same name were treated as one.
- Undoing a removed city didn't bring it back until the list was reopened.
- Hourly precipitation stayed in millimetres when using Fahrenheit.
- Switching between light and dark while the app was open left a mix of both.
- Gauges dropped to zero after a refresh while they were on screen.
- Hourly wind arrows were cut off at the top.
- Future days showed the sun's position for today.
- The arrows beside the humidity and UV gauges didn't move with the fill.
- The 8-day tabs showed the high temperature twice instead of high and low.
- The location permission dialog used the app's old name, "Climax".
- iOS had no location usage description, so it could not ask for permission.
- Opening the settings dialog logged errors, and the unit options showed no tap
  ripple.
- Changing the temperature unit did not refresh the weather unless the unit
  section was collapsed before closing settings.

## [1.0.0] - 2025-10-27

- First release.
