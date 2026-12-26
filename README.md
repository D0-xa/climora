# 🌦️ Climora — Flutter Weather App

Climora is a beautifully designed weather app built with Flutter, delivering real-time weather updates using the OpenWeather API. Whether you're planning your day or chasing storms, Climora gives you accurate forecasts with a sleek, responsive interface.

## 📱 Features

- 🌍 Global weather data powered by OpenWeather
- 📍 Location-based forecasts with geolocation support
- 🌡️ Temperature, humidity, wind speed, and pressure
- ⚠️ Weather alerts from national agencies
- 🗣️ In English, French, German, Portuguese (Brazil) and Spanish
- 🎨 Dynamic UI that adapts to weather conditions
- ⚡ Fast performance across Android and iOS

## 🛠️ Tech Stack
- Flutter — Cross-platform mobile framework
- Dart — Clean, reactive programming language
- OpenWeather API — Reliable weather data source

## 🚀 Getting Started
To run Climora locally:

1. Clone the repository and install the dependencies:

   ```bash
   git clone https://github.com/D0-xa/climora.git
   cd climora
   flutter pub get
   ```

2. Set up your own copy of the [proxy](tools/proxy/README.md), a small free server that holds your OpenWeather API key so that it never ships inside the app. Then create a file named `.env` in the project root with its address. The app won't build without this file:

   ```
   PROXY_URL=https://climora.<your account>.workers.dev
   ```

   For the feedback form, also set up the [feedback script](tools/feedback/README.md).

3. Run the app:

   ```bash
   flutter run
   ```

## 📸 Screenshots
<table>
  <tr>
    <td align="center" width="33%" valign="bottom">
      <img src="assets/home_screen.png" alt="London weather forecast with consistent overcast clouds" width="100%"/><hr/><em>Track rain probabilities and temperature trends at a glance</em>
    </td>
    <td align="center" width="33%" valign="bottom">
      <img src="assets/adaptive_forecast.png" alt="Rainy weather in Okrika with immersive animation" width="100%"/><hr/><em>Live visuals that reflect current conditions</em>
    </td>
    <td align="center" width="33%" valign="bottom">
      <img src="assets/future_forecasts.png" alt="8-day and hourly forecast with broken cloud conditions" width="100%"/><hr/><em>Plan ahead with detailed daily and hourly insights</em></td>
  </tr>
  <tr>
    <td align="center" width="33%" valign="bottom">
      <img src="assets/illustrations.jpg" alt="Detailed weather metrics and hourly humidity breakdown" width="100%"/><hr/><em>Monitor wind, humidity, UV index, and daylight hours in real time</em>
    </td>
    <td align="center" width="33%" valign="bottom">
      <img src="assets/cities.jpg" alt="Global weather overview with multiple saved locations" width="100%"/><hr/><em>Instantly compare conditions across global favorites. 8 Cities in one view</em>
    </td>
    <td align="center" width="33%" valign="bottom">
      <img src="assets/change_units.jpg" alt="Climora app settings screen with temperature unit options" width="100%"/><hr/><em>Manage your Climora account and switch between Celsius and Fahrenheit effortlessly</em></td>
  </tr>
</table>

## 📄 License
This project is licensed under the MIT License. See the LICENSE file for details.
