import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:climora/data/watch_files.dart';
import 'package:climora/models/city.dart';
import 'package:climora/models/watch.dart';

void main() {
  late Directory folder;
  late WatchFiles files;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('climora');
    files = WatchFiles(directory: () async => folder);
  });
  tearDown(() => folder.delete(recursive: true));

  test('reads what an older version left', () async {
    final watch = Watch(
      choices: (alerts: true, rain: false, follow: false),
      twentyFourHour: true,
      language: 'fr',
      savedAt: DateTime(2026, 12, 24),
    );
    final json =
        watch.toJson()
          ..remove('language')
          ..remove('wetUntil');
    expect(Watch.fromJson(json).language, 'en');
    expect(Watch.fromJson(json).wetUntil, isNull);
  });

  test('keeps everything', () async {
    const city = City(name: 'Lagos', lat: 6.5, lon: 3.4, country: 'NG');
    final time = DateTime(2026, 12, 24, 14, 20);
    final watch = Watch(
      choices: (alerts: true, rain: false, follow: true),
      twentyFourHour: false,
      language: 'fr',
      savedAt: time,
      place: city,
      picked: true,
      seen: const ['Dust|NiMet'],
      wetUntil: time,
    );
    final memory = WatchMemory(
      place: city,
      checkedAt: time,
      hasMinutes: false,
      alerts: const ['Wind|NiMet'],
      wetUntil: time,
    );
    // Twice, because the second one replaces a file.
    for (var i = 0; i < 2; i++) {
      await files.saveWatch(watch);
      await files.saveMemory(memory);
    }
    expect((await files.readWatch())!.toJson(), watch.toJson());
    expect((await files.readMemory()).toJson(), memory.toJson());
  });

  test('starts over without a file, or with one it cannot read', () async {
    expect(await files.readWatch(), isNull);
    expect((await files.readMemory()).checkedAt, isNull);
    await File('${folder.path}/watch.json').writeAsString('{"alerts":');
    await File('${folder.path}/watch_memory.json').writeAsString('[]');
    expect(await files.readWatch(), isNull);
    expect((await files.readMemory()).checkedAt, isNull);
  });
}
