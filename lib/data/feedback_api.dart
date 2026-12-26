import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

enum FeedbackKind {
  bug('Bug'),
  wrongWeather('Wrong weather'),
  design('Design'),
  idea('Idea'),
  other('Other');

  const FeedbackKind(this.label);

  /// For the developer. The app shows it in the user's language.
  final String label;
}

/// Why feedback could not be sent.
enum FeedbackFailure { offline, tooMany, server }

class FeedbackException implements Exception {
  const FeedbackException(this.failure);

  final FeedbackFailure failure;

  @override
  String toString() => 'FeedbackException(${failure.name})';
}

/// Sends feedback through the proxy to the Google Apps Script in
/// `tools/feedback`, which adds it to a sheet.
class FeedbackApi {
  const FeedbackApi({
    required this.proxy,
    required this.client,
    // Time for a screenshot on a slow connection.
    this.timeout = const Duration(seconds: 60),
  });

  /// The script cuts off anything longer.
  static const maxLength = 2000;

  final Uri proxy;
  final http.Client client;
  final Duration timeout;

  Future<void> send({
    required FeedbackKind kind,
    required String message,
    required String email,
    required String about,
    Uint8List? screenshot,
  }) async {
    final http.Response response;
    try {
      response = await client
          .post(
            proxy.replace(path: 'feedback'),
            headers: {'content-type': 'application/json'},
            body: jsonEncode({
              'kind': kind.label,
              'message': message,
              'email': email,
              'about': about,
              if (screenshot != null) 'screenshot': base64Encode(screenshot),
            }),
          )
          .timeout(timeout);
    } on Exception catch (e) {
      debugPrint('Could not send feedback: ${e.runtimeType}');
      throw const FeedbackException(FeedbackFailure.offline);
    }

    final Object? answer;
    try {
      answer = switch (response.statusCode) {
        200 => jsonDecode(utf8.decode(response.bodyBytes)),
        429 => const {'error': 'busy'},
        _ => null,
      };
    } on FormatException {
      throw const FeedbackException(FeedbackFailure.server);
    }

    switch (answer) {
      case {'ok': true}:
        return;
      case {'error': 'busy'}:
        throw const FeedbackException(FeedbackFailure.tooMany);
      case _:
        throw const FeedbackException(FeedbackFailure.server);
    }
  }
}
