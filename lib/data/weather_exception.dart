/// Why weather could not be loaded.
enum WeatherFailure {
  offline,
  timeout,
  badKey,
  rateLimited,
  badRequest,
  server,
  badData,
}

class WeatherException implements Exception {
  const WeatherException(this.failure, [this.detail]);

  final WeatherFailure failure;

  /// For debugging only. Must never contain the request URL, which holds the
  /// location.
  final String? detail;

  @override
  String toString() => 'WeatherException(${failure.name}, $detail)';
}
