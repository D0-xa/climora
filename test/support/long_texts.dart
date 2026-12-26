import 'fake_weather.dart';

/// For checking that everything fits.
void fillWithLongTexts(FakeOpenWeather weather) {
  // The longest text and widest numbers the cards are likely to get.
  final sky_ = sky(522, '09d', 'heavy intensity shower rain');
  final json = {'weather': sky_, 'wind_speed': 30, 'wind_deg': 50};
  weather
    ..reverse =
        ((_) => [
          placeJson(
            'Municipal Area Council',
            state: 'Federal Capital Territory',
            country: 'NG',
          ),
        ])
    ..oneCall =
        (_) => oneCallJson(
          // The longest sentence, with both rain and snow.
          minutes: [for (var i = 0; i < 60; i++) i < 11 || i > 50 ? 5 : 0],
          alerts: [
            for (final (i, event)
                in [
                  'Moderate thunderstorm and flash flooding warning',
                  'Unwetterwarnungsaktualisierungsmeldung',
                ].indexed)
              alertJson(
                event: event,
                start: testNow.add(Duration(days: 7 * i)),
                end: testNow.add(Duration(days: 7 + 7 * i)),
                text: 'Rivers are high and still rising. ' * 40,
                tags: ['Flood'],
              ),
          ],
          current: {
            ...json,
            'rain': {'1h': 5},
            'snow': {'1h': 5},
            'temp': -18.4,
            'uvi': 11,
          },
          hour: {
            ...json,
            'rain': {'1h': 12.5},
          },
          day: {
            ...json,
            'rain': 88.4,
            'temp': {'max': -11, 'min': -28},
            'summary': 'Expect a day of partly cloudy with rain',
          },
        );
}
