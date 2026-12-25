import 'package:climora/data/device_location.dart';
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

String describeLocationProblem(LocationProblem problem) => switch (problem) {
  LocationProblem.permissionNeeded ||
  LocationProblem.permissionDenied ||
  LocationProblem.permissionBlocked => "Climora can't use your location",
  LocationProblem.serviceOff => 'Location is turned off on this device',
  LocationProblem.unavailable => "Can't find your location right now",
};
