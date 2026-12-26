import 'package:flutter/widgets.dart' show Locale;
import 'package:intl/intl.dart';

import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/air_quality.dart';
import 'package:climora/models/units.dart';

import 'names.dart';

/// Turns the raw metric values in the models into text, the way the user chose to
/// read them, in their language.
///
/// Languages other than English need `loadDates` first.
class WeatherFormat {
  WeatherFormat(this.units, {this.twentyFourHour = true, AppText? texts})
    : texts = texts ?? lookupAppText(const Locale('en'));

  final Units units;
  final bool twentyFourHour;
  final AppText texts;

  String get _locale => texts.localeName;
  bool get _isEnglish => _locale == 'en';

  String _number(double value, {required int decimals}) =>
      (NumberFormat.decimalPattern(_locale)
            ..turnOffGrouping()
            ..minimumFractionDigits = decimals
            ..maximumFractionDigits = decimals)
          .format(value);

  String get speedUnit => switch (units.wind) {
    WindUnit.kmh => 'km/h',
    WindUnit.mph => 'mph',
    WindUnit.metresPerSecond => 'm/s',
    WindUnit.knots => texts.knotsShort,
  };

  String get pressureUnit => switch (units.pressure) {
    PressureUnit.mbar => 'mbar',
    PressureUnit.inHg => 'inHg',
    PressureUnit.mmHg => 'mmHg',
  };

  String get precipitationUnit => switch (units.precipitation) {
    PrecipitationUnit.mm => 'mm',
    PrecipitationUnit.inches => texts.inchesShort,
  };

  String temperature(double celsius) {
    final degrees = switch (units.temperature) {
      TemperatureUnit.celsius => celsius,
      TemperatureUnit.fahrenheit => celsius * 9 / 5 + 32,
    };
    return '${degrees.round()}°';
  }

  String windSpeed(double metresPerSecond) {
    final speed =
        metresPerSecond *
        switch (units.wind) {
          WindUnit.kmh => 3.6,
          WindUnit.mph => 2.236936,
          WindUnit.metresPerSecond => 1,
          WindUnit.knots => 1.943844,
        };
    return '${speed.round()}';
  }

  String pressure(double hPa) => switch (units.pressure) {
    // Other languages leave a number this short in one piece.
    PressureUnit.mbar =>
      _isEnglish
          ? NumberFormat('#,##0', 'en').format(hPa)
          : '${hPa.round()}',
    PressureUnit.inHg => _number(hPa * 0.02953, decimals: 2),
    PressureUnit.mmHg => '${(hPa * 0.750062).round()}',
  };

  /// A total, such as a whole day's.
  String precipitation(double mm) => switch (units.precipitation) {
    PrecipitationUnit.mm => _number(mm, decimals: 1),
    PrecipitationUnit.inches => _number(mm / 25.4, decimals: 2),
  };

  /// A single hour's amount, where a trace would otherwise round to zero.
  String hourlyPrecipitation(double mm) {
    final isMm = units.precipitation == PrecipitationUnit.mm;
    final least = isMm ? 0.25 : 0.01;
    final amount = isMm ? mm : mm / 25.4;
    return amount < least
        ? '<${_number(least, decimals: 2)}'
        : _number(amount, decimals: isMm ? 1 : 2);
  }

  /// Units the way a screen reader should say them.
  String get spokenSpeedUnit => switch (units.wind) {
    WindUnit.kmh => texts.kmhSpoken,
    WindUnit.mph => texts.mphSpoken,
    WindUnit.metresPerSecond => texts.metresPerSecondSpoken,
    WindUnit.knots => texts.knotsSpoken,
  };

  String get spokenPrecipitationUnit => switch (units.precipitation) {
    PrecipitationUnit.mm => texts.mmSpoken,
    PrecipitationUnit.inches => texts.inchesSpoken,
  };

  String get spokenPressureUnit => switch (units.pressure) {
    PressureUnit.mbar => texts.mbarSpoken,
    PressureUnit.inHg => texts.inHgSpoken,
    PressureUnit.mmHg => texts.mmHgSpoken,
  };

  String time(DateTime time) =>
      DateFormat(twentyFourHour ? 'HH:mm' : 'h:mm a', _locale).format(time);

  /// A time within a few weeks of [now], with the day unless it is today.
  ///
  /// Both must be local to the same place.
  String moment(DateTime time, {required DateTime now}) {
    final clock = this.time(time);
    if (isSameDay(time, now)) return clock;
    // A weekday alone could mean this week or the next.
    final isNear = time.difference(now).inDays.abs() < 6;
    final style = isNear ? DayStyle.weekday : DayStyle.short;
    return '${_date(time, style)} $clock';
  }

  /// The start of an hour, kept short because many sit side by side.
  ///
  /// [now] must be the local time at the same place as [hour].
  String hour(DateTime hour, {required DateTime now}) {
    if (isSameDay(hour, now) && hour.hour == now.hour) return texts.now;
    // Some places are half an hour off, so theirs don't start at zero minutes.
    return twentyFourHour || hour.minute != 0
        ? time(hour)
        : DateFormat('h a', _locale).format(hour);
  }

  /// [day] by itself, or "Today".
  String day(DateTime day, DayStyle style, {required DateTime now}) {
    if (isSameDay(day, now)) return texts.today;
    final date = _date(day, style);
    // Many languages write days in lower case, but not at the start of a line.
    return date[0].toUpperCase() + date.substring(1);
  }

  String _date(DateTime day, DayStyle style) {
    if (_isEnglish) return DateFormat(style.english).format(day);

    final short = DateFormat.MMMEd(_locale);
    return switch (style) {
      DayStyle.weekday => DateFormat.E(_locale),
      DayStyle.short => short,
      DayStyle.medium => DateFormat(
        short.pattern!.replaceFirst(RegExp('E+'), 'EEEE'),
        _locale,
      ),
      DayStyle.long => DateFormat.MMMMEEEEd(_locale),
    }.format(day);
  }

  String percent(num whole) => '${whole.round()}$percentSign';

  /// Some languages put a space in front.
  String get percentSign =>
      NumberFormat.percentPattern(_locale).format(0).substring(1);

  /// Rounds down to the nearest ten percent, so a small chance isn't overstated.
  String chance(double pop) =>
      // Nudged up first: 0.7 * 10 can come out just below 7.
      percent(((pop * 10 + 1e-9).floor() * 10).clamp(0, 100));

  String spokenChance(double pop) => texts.chanceOfPrecipitation(chance(pop));

  /// How much of a pollutant there is.
  String concentration(double amount) => '${_concentration(amount)} µg/m³';

  String spokenConcentration(double amount) =>
      texts.microgramsSpoken(_concentration(amount));

  String _concentration(double amount) =>
      _number(amount, decimals: amount < 10 ? 1 : 0);

  /// A slice of the air quality wheel, for screen readers.
  String airSlice(AirQuality air, AirLevel level) {
    final name = texts.airLevel(level);
    final progress = air.progressAt(level);
    if (progress == null) return texts.nothingAtLevel(name);
    return [
      name,
      texts.pollutantCount(air.pollutantsAt(level).length),
      // Nothing comes after the last level.
      if (level != AirLevel.values.last)
        texts.wayToLevel(
          percent((progress * 100).round()),
          texts.inSentence(texts.airLevel(AirLevel.values[level.index + 1])),
        ),
    ].join(', ');
  }
}

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

enum DayStyle {
  /// Wed
  weekday('E'),

  /// Wed 24 Sep
  short('E d MMM'),

  /// Wednesday 24 Sep
  medium('EEEE d MMM'),

  /// Wednesday 24 September
  long('EEEE d MMMM');

  const DayStyle(this.english);

  /// Other languages have an order of their own.
  final String english;
}
