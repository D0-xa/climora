import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:climora/data/feedback_api.dart';

void main() {
  final requests = <http.Request>[];
  setUp(requests.clear);

  Future<void> send(http.Response Function(http.Request) answer) => FeedbackApi(
    address: 'https://script.example/exec',
    client: MockClient((request) async {
      requests.add(request);
      return answer(request);
    }),
  ).send(kind: FeedbackKind.idea, message: 'Hé', email: '', about: 'Climora');

  Matcher failsWith(FeedbackFailure failure) => throwsA(
    isA<FeedbackException>().having((e) => e.failure, 'failure', failure),
  );

  test('follows Apps Script to its answer', () async {
    await send(
      (request) =>
          request.method == 'POST'
              ? http.Response(
                '',
                302,
                headers: {'location': 'https://answer.example/1'},
              )
              : http.Response('{"ok":true}', 200),
    );
    expect(requests.map((r) => r.method), ['POST', 'GET']);
    expect(jsonDecode(utf8.decode(requests.first.bodyBytes)), {
      'kind': 'Idea',
      'message': 'Hé',
      'email': '',
      'about': 'Climora',
    });
  });

  test('only counts as sent when the script says so', () async {
    for (final (body, status, failure) in [
      ('{"ok":false,"error":"busy"}', 200, FeedbackFailure.tooMany),
      ('{"ok":false,"error":"invalid"}', 200, FeedbackFailure.server),
      ('<html>Script error</html>', 200, FeedbackFailure.server),
      ('{"ok":true}', 500, FeedbackFailure.server),
    ]) {
      await expectLater(
        send((_) => http.Response(body, status)),
        failsWith(failure),
        reason: body,
      );
    }
  });

  test('a lost connection is told apart', () async {
    await expectLater(
      send((request) => throw http.ClientException('No route', request.url)),
      failsWith(FeedbackFailure.offline),
    );
  });
}
