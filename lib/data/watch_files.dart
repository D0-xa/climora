import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'package:climora/models/watch.dart';

/// Two small files between the app and the background check, which run side by
/// side. Each has only one writer, so neither can undo the other's changes.
class WatchFiles {
  const WatchFiles({this.directory = getApplicationSupportDirectory});

  final Future<Directory> Function() directory;

  Future<Watch?> readWatch() => _read('watch.json', Watch.fromJson);

  /// Only for the app.
  Future<void> saveWatch(Watch watch) => _write('watch.json', watch.toJson());

  Future<WatchMemory> readMemory() async =>
      await _read('watch_memory.json', WatchMemory.fromJson) ??
      const WatchMemory();

  /// Only for the background check.
  Future<void> saveMemory(WatchMemory memory) =>
      _write('watch_memory.json', memory.toJson());

  Future<T?> _read<T>(
    String name,
    T Function(Map<String, dynamic>) parse,
  ) async {
    final file = File('${(await directory()).path}/$name');
    try {
      return parse(
        jsonDecode(await file.readAsString()) as Map<String, dynamic>,
      );
    } on FileSystemException {
      // Not written yet.
      return null;
    } on Object catch (e) {
      debugPrint('Could not read $name: ${e.runtimeType}');
      return null;
    }
  }

  /// Renaming replaces the old file at once, so the other side never reads half
  /// of one.
  Future<void> _write(String name, Map<String, Object?> json) async {
    final path = '${(await directory()).path}/$name';
    final draft = File('$path.new');
    await draft.writeAsString(jsonEncode(json), flush: true);
    await draft.rename(path);
  }
}
