import 'package:climora/data/weather_exception.dart';

String describeFailure(WeatherFailure failure) => switch (failure) {
  WeatherFailure.offline => "Can't reach the Internet",
  WeatherFailure.timeout => 'The weather service took too long to respond',
  WeatherFailure.badKey => "The weather service didn't accept the app's key",
  WeatherFailure.rateLimited => 'Too many weather requests. Try again later',
  WeatherFailure.badRequest ||
  WeatherFailure.server ||
  WeatherFailure.badData => 'The weather service has a problem. Try again later',
};
