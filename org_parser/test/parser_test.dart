import 'package:org_parser/org_parser.dart';
import 'package:test/test.dart';

void main() {
  group('Parser', () {
    test(
      'serializes year, month, and days and creates LAST_MODIFIED if null',
      () {
        final generatedAt = DateTime.utc(2026, 12, 15, 20, 33, 0);
        final explicitModified = DateTime.utc(2026, 12, 14, 12, 0, 0);

        final entryWithoutTimestamp = DailyEntry(
          uid: 'uid-ship-release',
          type: EntryType.task,
          title: 'Ship release',
          state: TodoState.todo,
        );
        final entryWithTimestamp = DailyEntry(
          uid: 'uid-release-notes',
          type: EntryType.note,
          title: 'Release notes',
          lastModified: explicitModified,
        );

        final day = Day('15')
          ..addEntry(entryWithoutTimestamp)
          ..addEntry(entryWithTimestamp);

        final output = Parser.serialize('2026', 'December', [
          day,
        ], now: () => generatedAt);

        expect(entryWithoutTimestamp.lastModified, equals(generatedAt));
        expect(entryWithTimestamp.lastModified, equals(explicitModified));
        expect(
          output,
          equals(
            '#+TITLE: December, 2026\n\n'
            '* 15\n'
            '** TODO: Ship release\n'
            ':PROPERTIES:\n'
            ':UID: uid-ship-release\n'
            ':LAST_MODIFIED: 2026-12-15T20:33:00.000Z\n'
            ':END:\n\n'
            '** Note: Release notes\n'
            ':PROPERTIES:\n'
            ':UID: uid-release-notes\n'
            ':LAST_MODIFIED: 2026-12-14T12:00:00.000Z\n'
            ':END:\n\n\n',
          ),
        );
      },
    );

    test('deserializes days, entry types, dates, properties, and content', () {
      const input = '''#+TITLE: December, 2026

* 2026-12-15
** TODO: Book flights
<2026-12-15 08:15 Tue>
:PROPERTIES:
:CALENDAR_ID: personal-cal
:LAST_MODIFIED: 2026-12-15T07:30:00.000Z
:END:

Check baggage rules.
Confirm seat selection.

** DONE: Renew passport
<2026-12-10 Thu>
:PROPERTIES:
:LAST_MODIFIED: 2026-12-10T16:45:00.000Z
:END:

** Note: Travel checklist
:PROPERTIES:
:LAST_MODIFIED: 2026-12-12T09:10:00.000Z
:END:
Pack charger and adapter.
''';

      final days = Parser.deserialize(input);

      expect(days, hasLength(1));
      final day = days.first;
      expect(day.label, equals('2026-12-15'));
      expect(day.entries, hasLength(3));

      final task = day.entries[0];
      expect(task.type, equals(EntryType.task));
      expect(task.state, equals(TodoState.todo));
      expect(task.title, equals('Book flights'));
      expect(task.date, equals(DateTime(2026, 12, 15, 8, 15)));
      expect(task.calendarId, equals('personal-cal'));
      expect(task.lastModified, equals(DateTime.utc(2026, 12, 15, 7, 30, 0)));
      expect(
        task.content,
        equals('Check baggage rules.\nConfirm seat selection.'),
      );

      final doneTask = day.entries[1];
      expect(doneTask.type, equals(EntryType.task));
      expect(doneTask.state, equals(TodoState.done));
      expect(doneTask.title, equals('Renew passport'));
      expect(doneTask.date, equals(DateTime(2026, 12, 10, 0, 0)));
      expect(doneTask.calendarId, isNull);
      expect(
        doneTask.lastModified,
        equals(DateTime.utc(2026, 12, 10, 16, 45, 0)),
      );
      expect(doneTask.content, isNull);

      final note = day.entries[2];
      expect(note.type, equals(EntryType.note));
      expect(note.state, isNull);
      expect(note.title, equals('Travel checklist'));
      expect(note.lastModified, equals(DateTime.utc(2026, 12, 12, 9, 10, 0)));
      expect(note.content, equals('Pack charger and adapter.'));
    });

    test('normalizes CRLF line endings and ignores lines before first day', () {
      const crlfInput =
          '#+TITLE: December, 2026\r\n'
          '** Orphan entry ignored\r\n'
          '* 2026-12-15\r\n'
          '** Note: Windows line endings\r\n'
          ':PROPERTIES:\r\n'
          ':LAST_MODIFIED: 2026-12-15T14:00:00.000Z\r\n'
          ':END:\r\n'
          'Line 1\r\n'
          'Line 2\r\n';

      final days = Parser.deserialize(crlfInput);

      expect(days, hasLength(1));
      expect(days.first.entries, hasLength(1));
      expect(days.first.entries.first.title, equals('Windows line endings'));
      expect(
        days.first.entries.first.lastModified,
        equals(DateTime.utc(2026, 12, 15, 14, 0, 0)),
      );
      expect(days.first.entries.first.content, equals('Line 1\nLine 2'));
    });

    test('treats unknown or colon-less entry headers as notes', () {
      const input = '''* 2026-12-15
** Plain title without colon
** UNKNOWN: Something custom
''';

      final days = Parser.deserialize(input);
      final entries = days.first.entries;

      expect(entries, hasLength(2));
      expect(entries[0].type, equals(EntryType.note));
      expect(entries[0].title, equals('Plain title without colon'));
      expect(entries[1].type, equals(EntryType.note));
      expect(entries[1].title, equals('UNKNOWN: Something custom'));
    });

    test(
      'does not parse a date line after body content has already started',
      () {
        const input = '''* 2026-12-15
** Note: Meeting summary
Discussed timeline:
<2026-12-20 Sun>
''';

        final days = Parser.deserialize(input);
        final entry = days.first.entries.first;

        expect(entry.date, isNull);
        expect(entry.content, equals('Discussed timeline:\n<2026-12-20 Sun>'));
      },
    );

    test('ignores CALENDAR_ID on notes or when value is empty', () {
      const input = '''* 2026-12-15
** Note: Reading note
:PROPERTIES:
:CALENDAR_ID: should-not-apply
:END:
** TODO: Empty calendar id task
:PROPERTIES:
:CALENDAR_ID:    
:END:
''';

      final days = Parser.deserialize(input);
      expect(days.first.entries[0].calendarId, isNull);
      expect(days.first.entries[1].calendarId, isNull);
    });
  });
}
