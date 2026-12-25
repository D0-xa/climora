import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

enum FeedbackKind {
  problem('Problem'),
  idea('Idea'),
  other('Other');

  const FeedbackKind(this.label);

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

/// Sends feedback to the Google Apps Script in `tools/feedback`, which adds it
/// to a sheet.
class FeedbackApi {
  const FeedbackApi({
    required this.address,
    required this.client,
    this.timeout = const Duration(seconds: 20),
  });

  /// The script cuts off anything longer.
  static const maxLength = 2000;

  /// Empty when the app was built without one, and feedback can't be sent.
  final String address;
  final http.Client client;
  final Duration timeout;

  bool get isAvailable => address.isNotEmpty;

  Future<void> send({
    required FeedbackKind kind,
    required String message,
    required String email,
    required String about,
  }) async {
    final Object? answer;
    try {
      answer = await _post({
        'kind': kind.label,
        'message': message,
        'email': email,
        'about': about,
      }).timeout(timeout);
    } on FormatException {
      // Google answers with a web page when the script itself fails.
      throw const FeedbackException(FeedbackFailure.server);
    } on Exception catch (e) {
      debugPrint('Could not send feedback: ${e.runtimeType}');
      throw const FeedbackException(FeedbackFailure.offline);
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

  Future<Object?> _post(Map<String, String> feedback) async {
    var response = await client.post(
      Uri.parse(address),
      headers: {'content-type': 'application/json'},
      body: jsonEncode(feedback),
    );
    // Apps Script has run by now, and serves its answer from another address.
    // Dart only follows redirects by itself for GET.
    final next = response.headers['location'];
    if (response.statusCode == 302 && next != null) {
      response = await client.get(Uri.parse(next));
    }
    if (response.statusCode != 200) return null;
    return jsonDecode(utf8.decode(response.bodyBytes));
  }
}
