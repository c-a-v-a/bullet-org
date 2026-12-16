import 'package:bullet_sync_server/src/sync_engine.dart';
import 'package:bullet_sync_server/src/sync_protocol.dart';
import 'package:org_parser/org_parser.dart';
import 'package:test/test.dart';

void main() {
  late SyncEngine engine;

  setUp(() {
    engine = SyncEngine();
  });

  EntryArchive archiveWithEntry({
    String year = '2026',
    String month = 'December',
    String dayLabel = 'Wednesday, 16',
    required DailyEntry entry,
  }) {
    final day = Day(dayLabel)..addEntry(entry);
    return {
      year: {
        month: [day],
      },
    };
  }

  test('newer lastModified wins when merging two archives', () {
    final older = DateTime.utc(2026, 12, 16, 10, 0);
    final newer = DateTime.utc(2026, 12, 16, 11, 0);
    const sharedUid = 'uid-write-tests';

    final target = archiveWithEntry(
      entry: DailyEntry(
        uid: sharedUid,
        type: EntryType.task,
        title: 'Write tests',
        state: TodoState.todo,
        lastModified: newer,
      ),
    );

    final source = archiveWithEntry(
      entry: DailyEntry(
        uid: sharedUid,
        type: EntryType.task,
        title: 'Write tests',
        state: TodoState.done,
        lastModified: older,
      ),
    );

    final result = engine.mergeArchives(
      targetArchive: target,
      sourceArchive: source,
      tombstones: {},
    );

    final mergedEntry =
        result.mergedArchive['2026']!['December']!.first.entries.single;
    expect(mergedEntry.uid, sharedUid);
    expect(mergedEntry.state, TodoState.todo);
    expect(mergedEntry.lastModified, newer);
  });

  test('preferSourceOnTie breaks equal lastModified timestamps', () {
    final timestamp = DateTime.utc(2026, 12, 16, 12, 0);
    const sharedUid = 'uid-meeting-notes';

    final target = archiveWithEntry(
      entry: DailyEntry(
        uid: sharedUid,
        type: EntryType.note,
        title: 'Meeting notes',
        content: 'Server version',
        lastModified: timestamp,
      ),
    );

    final source = archiveWithEntry(
      entry: DailyEntry(
        uid: sharedUid,
        type: EntryType.note,
        title: 'Meeting notes',
        content: 'Client version',
        lastModified: timestamp,
      ),
    );

    final pullResult = engine.mergeArchives(
      targetArchive: target,
      sourceArchive: source,
      tombstones: {},
      preferSourceOnTie: false,
    );
    expect(
      pullResult
          .mergedArchive['2026']!['December']!
          .first
          .entries
          .single
          .content,
      'Server version',
    );

    final pushResult = engine.mergeArchives(
      targetArchive: target,
      sourceArchive: source,
      tombstones: {},
      preferSourceOnTie: true,
    );
    expect(
      pushResult
          .mergedArchive['2026']!['December']!
          .first
          .entries
          .single
          .content,
      'Client version',
    );
  });

  test('tombstone newer than lastModified keeps entry deleted', () {
    final modifiedAt = DateTime.utc(2026, 12, 16, 9, 0);
    final deletedAt = DateTime.utc(2026, 12, 16, 10, 0);

    final entry = DailyEntry(
      type: EntryType.task,
      title: 'Old task',
      lastModified: modifiedAt,
    );

    final key = engine.entryKey(entry: entry);

    final result = engine.mergeArchives(
      targetArchive: {},
      sourceArchive: archiveWithEntry(entry: entry),
      tombstones: {key: deletedAt},
    );

    expect(result.mergedArchive, isEmpty);
    expect(result.tombstones[key], deletedAt);
  });

  test(
    'entry modified after tombstone resurrects entry and clears tombstone',
    () {
      final deletedAt = DateTime.utc(2026, 12, 16, 9, 0);
      final updatedAt = DateTime.utc(2026, 12, 16, 10, 30);

      final entry = DailyEntry(
        type: EntryType.task,
        title: 'Re-added task',
        state: TodoState.todo,
        lastModified: updatedAt,
      );

      final key = engine.entryKey(entry: entry);

      final result = engine.mergeArchives(
        targetArchive: archiveWithEntry(entry: entry),
        sourceArchive: {},
        tombstones: {key: deletedAt},
      );

      expect(
        result.mergedArchive['2026']!['December']!.first.entries.single.title,
        'Re-added task',
      );
      expect(result.tombstones.containsKey(key), isFalse);
    },
  );
}
