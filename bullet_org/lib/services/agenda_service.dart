import 'package:bullet_org/stores/entry_archive_store.dart';
import 'package:org_parser/org_parser.dart';

class AgendaService {
  List<DailyEntry> agendaToday(EntryArchive archive) {
    final now = DateTime.now();
    final startOfToday = _dateOnly(now);
    final endOfToday = startOfToday.add(const Duration(days: 1));

    return _collectScheduledTasks(
      archive: archive,
      startInclusive: startOfToday,
      endExclusive: endOfToday,
    );
  }

  List<DailyEntry> agendaWeek(EntryArchive archive) {
    final now = DateTime.now();
    final startOfToday = _dateOnly(now);
    final endOfWindow = startOfToday.add(const Duration(days: 7));

    return _collectScheduledTasks(
      archive: archive,
      startInclusive: startOfToday,
      endExclusive: endOfWindow,
    );
  }

  List<DailyEntry> _collectScheduledTasks({
    required EntryArchive archive,
    required DateTime startInclusive,
    required DateTime endExclusive,
  }) {
    final tasks = <DailyEntry>[];

    for (final monthsMap in archive.values) {
      for (final days in monthsMap.values) {
        for (final day in days) {
          for (final entry in day.entries) {
            if (entry.type != EntryType.task || entry.date == null) {
              continue;
            }

            final entryDate = entry.date!;
            if (!entryDate.isBefore(startInclusive) &&
                entryDate.isBefore(endExclusive)) {
              tasks.add(entry);
            }
          }
        }
      }
    }

    tasks.sort(_compareScheduledTasks);

    return tasks;
  }

  int _compareScheduledTasks(DailyEntry a, DailyEntry b) {
    final dateA = a.date!;
    final dateB = b.date!;

    final dayA = _dateOnly(dateA);
    final dayB = _dateOnly(dateB);

    final dayComparison = dayA.compareTo(dayB);
    if (dayComparison != 0) {
      return dayComparison;
    }

    final isAllDayA = _isWholeDay(dateA);
    final isAllDayB = _isWholeDay(dateB);

    if (isAllDayA != isAllDayB) {
      return isAllDayA ? -1 : 1;
    }

    return dateA.compareTo(dateB);
  }

  bool _isWholeDay(DateTime date) => date.hour == 0 && date.minute == 0;

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);
}
