import 'package:org_parser/org_parser.dart';
import 'package:test/test.dart';

void main() {
  group('DailyEntry', () {
    test(
      'formats a basic note with auto-generated LAST_MODIFIED when null',
      () {
        final fixedNow = DateTime.utc(2026, 12, 15, 20, 33, 0);
        final entry = DailyEntry(
          uid: 'uid-note-1',
          type: EntryType.note,
          title: 'Architecture thoughts',
        );

        final formatted = entry.toOrgString(now: () => fixedNow);

        expect(entry.lastModified, equals(fixedNow));
        expect(
          formatted,
          equals(
            '** Note: Architecture thoughts\n'
            ':PROPERTIES:\n'
            ':UID: uid-note-1\n'
            ':LAST_MODIFIED: 2026-12-15T20:33:00.000Z\n'
            ':END:\n',
          ),
        );
      },
    );

    test('auto-generates a non-empty UID when omitted', () {
      final entry = DailyEntry(
        type: EntryType.note,
        title: 'Auto UID note',
        lastModified: DateTime.utc(2026, 12, 15, 20, 33, 0),
      );

      expect(entry.uid, isNotEmpty);
      expect(entry.toString(), contains(':UID: ${entry.uid}'));
    });

    test('formats a task defaulting null state to TODO', () {
      final modified = DateTime.utc(2026, 12, 15, 10, 0, 0);
      final entry = DailyEntry(
        uid: 'uid-task-1',
        type: EntryType.task,
        title: 'Write unit tests',
        lastModified: modified,
      );

      expect(
        entry.toString(),
        equals(
          '** TODO: Write unit tests\n'
          ':PROPERTIES:\n'
          ':UID: uid-task-1\n'
          ':LAST_MODIFIED: 2026-12-15T10:00:00.000Z\n'
          ':END:\n',
        ),
      );
    });

    test('formats a completed task as DONE', () {
      final modified = DateTime.utc(2026, 12, 15, 11, 30, 0);
      final entry = DailyEntry(
        uid: 'uid-task-2',
        type: EntryType.task,
        title: 'Set up CI',
        state: TodoState.done,
        lastModified: modified,
      );

      expect(
        entry.toString(),
        equals(
          '** DONE: Set up CI\n'
          ':PROPERTIES:\n'
          ':UID: uid-task-2\n'
          ':LAST_MODIFIED: 2026-12-15T11:30:00.000Z\n'
          ':END:\n',
        ),
      );
    });

    test('formats date without time when hour and minute are zero', () {
      // 2026-12-15 is a Tuesday (Tue)
      final modified = DateTime.utc(2026, 12, 15, 8, 0, 0);
      final entry = DailyEntry(
        uid: 'uid-task-3',
        type: EntryType.task,
        title: 'Pay invoice',
        state: TodoState.todo,
        date: DateTime(2026, 12, 15, 0, 0),
        lastModified: modified,
      );

      expect(
        entry.toString(),
        equals(
          '** TODO: Pay invoice\n'
          '<2026-12-15 Tue>\n'
          ':PROPERTIES:\n'
          ':UID: uid-task-3\n'
          ':LAST_MODIFIED: 2026-12-15T08:00:00.000Z\n'
          ':END:\n',
        ),
      );
    });

    test('formats date with padded time and weekday when time is non-zero', () {
      // 2026-12-19 is a Saturday (Sat)
      final modified = DateTime.utc(2026, 12, 15, 9, 0, 0);
      final entry = DailyEntry(
        uid: 'uid-task-4',
        type: EntryType.task,
        title: 'Dentist appointment',
        state: TodoState.todo,
        date: DateTime(2026, 12, 19, 9, 5),
        lastModified: modified,
      );

      expect(
        entry.toString(),
        equals(
          '** TODO: Dentist appointment\n'
          '<2026-12-19 09:05 Sat>\n'
          ':PROPERTIES:\n'
          ':UID: uid-task-4\n'
          ':LAST_MODIFIED: 2026-12-15T09:00:00.000Z\n'
          ':END:\n',
        ),
      );
    });

    test('includes PROPERTIES drawer with UID, trimmed CALENDAR_ID, and LAST_MODIFIED', () {
      final modified = DateTime.utc(2026, 12, 16, 12, 0, 0);
      final entry = DailyEntry(
        uid: 'uid-task-5',
        type: EntryType.task,
        title: 'Team sync',
        state: TodoState.todo,
        date: DateTime(2026, 12, 16, 14, 30),
        calendarId: '  cal-work-123  ',
        lastModified: modified,
        content: 'Prepare sprint notes.',
      );

      expect(
        entry.toString(),
        equals(
          '** TODO: Team sync\n'
          '<2026-12-16 14:30 Wed>\n'
          ':PROPERTIES:\n'
          ':UID: uid-task-5\n'
          ':CALENDAR_ID: cal-work-123\n'
          ':LAST_MODIFIED: 2026-12-16T12:00:00.000Z\n'
          ':END:\n'
          'Prepare sprint notes.\n',
        ),
      );
    });

    test('omits CALENDAR_ID when blank or when entry is a note while keeping UID and LAST_MODIFIED', () {
      final modified = DateTime.utc(2026, 12, 15, 18, 45, 0);
      final blankCalTask = DailyEntry(
        uid: 'uid-blank-cal',
        type: EntryType.task,
        title: 'Task with blank cal',
        calendarId: '   ',
        lastModified: modified,
      );
      final noteWithCal = DailyEntry(
        uid: 'uid-note-cal',
        type: EntryType.note,
        title: 'Note with cal',
        calendarId: 'cal-ignored',
        lastModified: modified,
      );

      expect(
        blankCalTask.toString(),
        equals(
          '** TODO: Task with blank cal\n'
          ':PROPERTIES:\n'
          ':UID: uid-blank-cal\n'
          ':LAST_MODIFIED: 2026-12-15T18:45:00.000Z\n'
          ':END:\n',
        ),
      );
      expect(
        noteWithCal.toString(),
        equals(
          '** Note: Note with cal\n'
          ':PROPERTIES:\n'
          ':UID: uid-note-cal\n'
          ':LAST_MODIFIED: 2026-12-15T18:45:00.000Z\n'
          ':END:\n',
        ),
      );
    });
  });
}
