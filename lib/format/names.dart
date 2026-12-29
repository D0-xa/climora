import 'package:climora/data/device_location.dart';
import 'package:climora/data/feedback_api.dart';
import 'package:climora/data/notifications.dart';
import 'package:climora/data/weather_exception.dart';
import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/air_quality.dart';
import 'package:climora/models/city.dart';
import 'package:climora/models/forecast.dart';
import 'package:climora/models/next_hour.dart';
import 'package:climora/theme/weather_art.dart';

/// Values in the user's language. `WeatherFormat` has those with a number, date or
/// unit in them.
extension Names on AppText {
  /// [text] as it goes inside a sentence. German keeps its capitals, because all
  /// nouns have one.
  String inSentence(String text) =>
      localeName == 'de' || text.isEmpty
          ? text
          : text[0].toLowerCase() + text.substring(1);

  /// The name in this language, if OpenWeather has one.
  String city(City city) =>
      city.isUnnamed ? currentLocation : city.names?[localeName] ?? city.name;

  /// All of https://openweathermap.org/weather-conditions. The app has its own
  /// words, so they also change with the language offline.
  String sky(SkyCondition sky) => switch (sky.id) {
    200 => sky200,
    201 => sky201,
    202 => sky202,
    210 => sky210,
    211 => sky211,
    212 => sky212,
    221 => sky221,
    230 => sky230,
    231 => sky231,
    232 => sky232,
    300 => sky300,
    301 => sky301,
    302 => sky302,
    310 => sky310,
    311 => sky311,
    312 => sky312,
    313 => sky313,
    314 => sky314,
    321 => sky321,
    500 => sky500,
    501 => sky501,
    502 => sky502,
    503 => sky503,
    504 => sky504,
    511 => sky511,
    520 => sky520,
    521 => sky521,
    522 => sky522,
    531 => sky531,
    600 => sky600,
    601 => sky601,
    602 => sky602,
    611 => sky611,
    612 => sky612,
    613 => sky613,
    615 => sky615,
    616 => sky616,
    620 => sky620,
    621 => sky621,
    622 => sky622,
    701 => sky701,
    711 => sky711,
    721 => sky721,
    731 => sky731,
    741 => sky741,
    751 => sky751,
    761 => sky761,
    762 => sky762,
    771 => sky771,
    781 => sky781,
    800 => sky800,
    801 => sky801,
    802 => sky802,
    803 => sky803,
    804 => sky804,
    // Not on the list, so OpenWeather's own word for it, in English.
    _ => sky.description,
  };

  String windStrength(double metresPerSecond) =>
      switch (metresPerSecond * 3.6) {
        < 6 => windCalm,
        < 20 => windLight,
        < 39 => windModerate,
        < 62 => windStrong,
        < 101 => windStorm,
        _ => windSevere,
      };

  String windDirection(double degrees) => switch (degrees) {
    < 11 || > 349 => fromNorth,
    < 80 => fromNortheast,
    < 101 => fromEast,
    < 170 => fromSoutheast,
    < 191 => fromSouth,
    < 260 => fromSouthwest,
    < 281 => fromWest,
    _ => fromNorthwest,
  };

  String uvLevel(UvLevel level) => switch (level) {
    UvLevel.low => uvLow,
    UvLevel.moderate => uvModerate,
    UvLevel.high => uvHigh,
    UvLevel.veryHigh => uvVeryHigh,
    UvLevel.extreme => uvExtreme,
  };

  String airLevel(AirLevel level) => switch (level) {
    AirLevel.good => airGood,
    AirLevel.fair => airFair,
    AirLevel.moderate => airModerate,
    AirLevel.poor => airPoor,
    AirLevel.veryPoor => airVeryPoor,
  };

  String pollutant(Pollutant pollutant) => switch (pollutant) {
    Pollutant.fineDust => fineDust,
    Pollutant.dust => dust,
    Pollutant.ozone => ozone,
    Pollutant.nitrogenDioxide => nitrogenDioxide,
    Pollutant.sulphurDioxide => sulphurDioxide,
    Pollutant.carbonMonoxide => carbonMonoxide,
  };

  String feedbackKind(FeedbackKind kind) => switch (kind) {
    FeedbackKind.bug => feedbackBug,
    FeedbackKind.wrongWeather => feedbackWrongWeather,
    FeedbackKind.design => feedbackDesign,
    FeedbackKind.idea => feedbackIdea,
    FeedbackKind.other => feedbackOther,
  };

  ({String name, String hint}) channel(NotificationChannel channel) =>
      switch (channel) {
        NotificationChannel.alerts => (
          name: weatherAlerts,
          hint: alertsChannelHint,
        ),
        NotificationChannel.rain => (
          name: rainChannel,
          hint: rainChannelHint,
        ),
      };

  String failure(WeatherFailure failure) => switch (failure) {
    WeatherFailure.offline => offline,
    WeatherFailure.timeout => timedOut,
    WeatherFailure.badKey => badKey,
    WeatherFailure.rateLimited => rateLimited,
    WeatherFailure.badRequest ||
    WeatherFailure.server ||
    WeatherFailure.badData => serviceProblem,
  };

  String locationProblem(LocationProblem problem) => switch (problem) {
    LocationProblem.permissionNeeded ||
    LocationProblem.permissionDenied ||
    LocationProblem.permissionBlocked => locationNotAllowed,
    LocationProblem.serviceOff => locationOff,
    LocationProblem.unavailable => locationNotFound,
  };

  /// How old weather is, or "Now" for as long as OpenWeather has nothing newer.
  String age(Duration age) {
    if (age.inMinutes < 10) return now;
    if (age.inHours < 1) return updatedMinutes(age.inMinutes);
    if (age.inDays < 2) return updatedHours(age.inHours);
    return updatedDays(age.inDays);
  }

  /// When rain or snow starts or stops, such as "Light rain starting in 32 min".
  ///
  /// Set [roughly] where the minutes don't count down.
  String nextHour(NextHour next, {bool roughly = false}) {
    final NextHour(:startsIn, :stopsIn, :returnsIn, :minutes) = next;
    final what = rainOrSnow(next);

    if (startsIn > 0) {
      return roughly
          ? startingInAbout(what, startsIn)
          : startingIn(what, startsIn);
    }
    if (stopsIn == null) {
      final length = minutes.length;
      return length < 55
          ? forAtLeastMinutes(what, length)
          : forAtLeastHour(what);
    }
    return returnsIn == null
        ? stoppingIn(what, stopsIn)
        : stoppingInAndBack(what, stopsIn, returnsIn);
  }

  /// Such as "Light rain".
  String rainOrSnow(NextHour next) {
    // The usual limits for rain, in mm per hour.
    final (rain, snow, both) = switch (next.peak) {
      < 2.5 => (lightRain, lightSnow, lightRainAndSnow),
      < 7.6 => (moderateRain, moderateSnow, moderateRainAndSnow),
      _ => (heavyRain, heavySnow, heavyRainAndSnow),
    };
    return switch (next.kind) {
      PrecipitationKind.rain => rain,
      PrecipitationKind.snow => snow,
      PrecipitationKind.both => both,
    };
  }

  /// Based on the British government's advice, which has fewer levels:
  /// https://www.gov.uk/government/publications/health-effects-of-air-pollution
  String airAdvice(AirLevel level) => switch (level) {
    AirLevel.good => airGoodAdvice,
    AirLevel.fair => airFairAdvice,
    AirLevel.moderate => airModerateAdvice,
    AirLevel.poor => airPoorAdvice,
    AirLevel.veryPoor => airVeryPoorAdvice,
  };

  /// What is mostly behind the level, or null when the air is good.
  String? airCause(AirQuality air) => switch (air.cause) {
    final cause? => mostly(inSentence(pollutant(cause))),
    null => null,
  };

  /// For screen readers, without the symbols, which they read letter by letter.
  List<String> airSpoken(AirQuality air) => [
    levelOutOf('${air.level.number}', AirLevel.values.length),
    airLevel(air.level),
    if (airCause(air) case final cause?) cause,
    airAdvice(air.level),
  ];
}
