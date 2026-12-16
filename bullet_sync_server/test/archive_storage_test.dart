import 'dart:io';

import 'package:bullet_sync_server/src/archive_storage.dart';
import 'package:org_parser/org_parser.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory tempDir;
  late ArchiveStorage storage;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp(
      'bullet_sync_storage_test_',
    );
    storage = ArchiveStorage(rootDirectory: tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('saves and reloads EntryArchive using .org files', () async {
    final day = Day('Wednesday, 16')
      ..addEntry(
        DailyEntry(
          type: EntryType.task,
          title: 'Ship sync server',
          state: TodoState.done,
          content: 'Verify .org serialization',
          lastModified: DateTime.utc(2026, 12, 16, 14, 0),
        ),
      );

    await storage.saveArchive({
      '2026': {
        'December': [day],
      },
    });

    final orgFile = File(p.join(tempDir.path, '2026', 'December.org'));
    expect(await orgFile.exists(), isTrue);

    final loaded = await storage.loadArchive();
    final loadedDays = loaded['2026']?['December'];
    expect(loadedDays, isNotNull);
    expect(loadedDays!.length, 1);
    expect(loadedDays.first.label, 'Wednesday, 16');
    expect(loadedDays.first.entries.length, 1);
    expect(loadedDays.first.entries.first.title, 'Ship sync server');
    expect(loadedDays.first.entries.first.state, TodoState.done);
  });
}
