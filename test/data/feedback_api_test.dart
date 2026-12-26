import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:climora/data/feedback_api.dart';

void main() {
  final requests = <http.Request>[];
  setUp(requests.clear);

  Future<void> send(
    http.Response Function(http.Request) answer, {
    Uint8List? screenshot,
  }) => FeedbackApi(
    proxy: Uri.parse('https://proxy.example'),
    client: MockClient((request) async {
      requests.add(request);
      return answer(request);
    }),
  ).send(
    kind: FeedbackKind.wrongWeather,
    message: 'Hé',
    email: '',
    about: 'Climora',
    screenshot: screenshot,
  );

  Matcher failsWith(FeedbackFailure failure) => throwsA(
    isA<FeedbackException>().having((e) => e.failure, 'failure', failure),
  );

  test('goes to the proxy, with a screenshot if there is one', () async {
    http.Response ok(http.Request _) => http.Response('{"ok":true}', 200);
    await send(ok);
    await send(ok, screenshot: Uint8List.fromList([255, 216, 255]));
    const text = {
      'kind': 'Wrong weather',
      'message': 'Hé',
      'email': '',
      'about': 'Climora',
    };
    expect(requests.map((r) => '${r.method} ${r.url}').toSet(), {
      'POST https://proxy.example/feedback',
    });
    expect(requests.map((r) => jsonDecode(utf8.decode(r.bodyBytes))), [
      text,
      {...text, 'screenshot': '/9j/'},
    ]);
  });

  test('only counts as sent when the script says so', () async {
    for (final (body, status, failure) in [
      ('{"ok":false,"error":"busy"}', 200, FeedbackFailure.tooMany),
      ('{"ok":false,"error":"invalid"}', 200, FeedbackFailure.server),
      ('<html>Script error</html>', 200, FeedbackFailure.server),
      ('{"ok":true}', 500, FeedbackFailure.server),
      ('', 429, FeedbackFailure.tooMany),
      ('', 413, FeedbackFailure.server),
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
