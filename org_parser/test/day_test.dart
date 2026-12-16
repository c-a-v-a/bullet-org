import 'package:org_parser/org_parser.dart';
import 'package:test/test.dart';

void main() {
  group('Day', () {
    test('stores label and accumulates entries', () {
      final day = Day('2026-12-15');
      final first = DailyEntry(
        uid: 'uid-morning',
        type: EntryType.note,
        title: 'Morning log',
      );
      final second = DailyEntry(
        uid: 'uid-review',
        type: EntryType.task,
        title: 'Review PR',
      );

      day.addEntry(first);
      day.addEntry(second);

      expect(day.label, equals('2026-12-15'));
      expect(day.entries, equals([first, second]));
    });

    test('formats day header and entries in toString', () {
      final modified = DateTime.utc(2026, 12, 15, 20, 33, 0);
      final day = Day('2026-12-15')
        ..addEntry(
          DailyEntry(
            uid: 'uid-first',
            type: EntryType.note,
            title: 'First',
            lastModified: modified,
          ),
        )
        ..addEntry(
          DailyEntry(
            uid: 'uid-second',
            type: EntryType.task,
            title: 'Second',
            state: TodoState.done,
            lastModified: modified,
          ),
        );

      expect(
        day.toString(),
        equals(
          '* 2026-12-15\n'
          '** Note: First\n'
          ':PROPERTIES:\n'
          ':UID: uid-first\n'
          ':LAST_MODIFIED: 2026-12-15T20:33:00.000Z\n'
          ':END:\n\n'
          '** DONE: Second\n'
          ':PROPERTIES:\n'
          ':UID: uid-second\n'
          ':LAST_MODIFIED: 2026-12-15T20:33:00.000Z\n'
          ':END:\n\n',
        ),
      );
    });
  });
}
