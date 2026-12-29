import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nirai_mobile/services/storage/history_store.dart';
import 'package:nirai_mobile/services/storage/settings_store.dart';

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('nirai'));
  tearDown(() => dir.delete(recursive: true));

  test('settings survive a restart and bad files fall back', () async {
    final file = File('${dir.path}/settings.json');
    await SettingsStore(file)
        .update(const AppSettings(cameraUrl: 'http://cam.local/stream'));
    final again = SettingsStore(file);
    await again.load();
    expect(again.value.cameraUrl, 'http://cam.local/stream');

    await file.writeAsString('not json');
    final broken = SettingsStore(file);
    await broken.load();
    expect(broken.value.cameraUrl, isEmpty);
    expect(broken.lastError, isNotNull);
  });

  test('history is bounded and skips damaged lines', () async {
    final file = File('${dir.path}/history.jsonl');
    await file.writeAsString('garbage\n');
    final store = HistoryStore(file, maxEntries: 3);
    await store.load();
    for (var i = 0; i < 10; i++) {
      store.add(HistoryCategory.command, 'app', 'event $i');
    }
    await store.flush();
    final again = HistoryStore(file, maxEntries: 3);
    await again.load();
    expect(again.entries.map((e) => e.message),
        ['event 9', 'event 8', 'event 7']);
  });
}
