import 'package:org_parser/src/daily_entry.dart';
import 'package:org_parser/src/day.dart';

class Parser {
  static final RegExp _dateLinePattern = RegExp(
    r'^\s*<(\d{4})-(\d{2})-(\d{2})(?:\s+(\d{2}):(\d{2}))?\s+[A-Za-z]{3}>\s*$',
  );
  static final RegExp _propertiesStartPattern = RegExp(
    r'^\s*:PROPERTIES:\s*$',
    caseSensitive: false,
  );
  static final RegExp _propertiesEndPattern = RegExp(
    r'^\s*:END:\s*$',
    caseSensitive: false,
  );
  static final RegExp _calendarIdLinePattern = RegExp(
    r'^\s*:CALENDAR_ID:\s*(.+?)\s*$',
    caseSensitive: false,
  );
  static final RegExp _lastModifiedLinePattern = RegExp(
    r'^\s*:LAST_MODIFIED:\s*(.+?)\s*$',
    caseSensitive: false,
  );
  static final RegExp _uidLinePattern = RegExp(
    r'^\s*:UID:\s*(.+?)\s*$',
    caseSensitive: false,
  );

  static List<Day> deserialize(String content) {
    final normalized = content.replaceAll('\r\n', '\n');
    final lines = normalized.split('\n');

    final List<Day> days = [];
    Day? currentDay;
    DailyEntry? currentEntry;
    bool inPropertiesDrawer = false;
    final List<String> contentLines = [];

    void finalizeEntry() {
      if (currentDay != null && currentEntry != null) {
        while (contentLines.isNotEmpty && contentLines.first.trim().isEmpty) {
          contentLines.removeAt(0);
        }
        while (contentLines.isNotEmpty && contentLines.last.trim().isEmpty) {
          contentLines.removeLast();
        }

        currentEntry!.content = contentLines.isEmpty
            ? null
            : contentLines.join('\n');
        currentDay!.addEntry(currentEntry!);

        currentEntry = null;
        inPropertiesDrawer = false;
        contentLines.clear();
      }
    }

    void finalizeDay() {
      finalizeEntry();
      if (currentDay != null) {
        days.add(currentDay!);
        currentDay = null;
      }
    }

    for (final line in lines) {
      if (line.startsWith('* ')) {
        finalizeDay();
        currentDay = Day(line.substring(2).trim());
        continue;
      }

      if (currentDay == null) {
        continue;
      }

      if (line.startsWith('** ')) {
        finalizeEntry();
        currentEntry = _parseEntryHeader(line.substring(3).trim());
        continue;
      }

      if (currentEntry != null) {
        if (_propertiesStartPattern.hasMatch(line)) {
          inPropertiesDrawer = true;
          continue;
        }

        if (inPropertiesDrawer) {
          if (_propertiesEndPattern.hasMatch(line)) {
            inPropertiesDrawer = false;
            continue;
          }

          if (currentEntry!.type == EntryType.task) {
            final calMatch = _calendarIdLinePattern.firstMatch(line);
            if (calMatch != null) {
              final value = calMatch.group(1)?.trim();
              if (value != null && value.isNotEmpty) {
                currentEntry!.calendarId = value;
              }
            }
          }

          final modMatch = _lastModifiedLinePattern.firstMatch(line);
          if (modMatch != null) {
            final rawTimestamp = modMatch.group(1)?.trim();
            if (rawTimestamp != null && rawTimestamp.isNotEmpty) {
              currentEntry!.lastModified = DateTime.tryParse(rawTimestamp);
            }
          }

          final uidMatch = _uidLinePattern.firstMatch(line);
          if (uidMatch != null) {
            final rawUid = uidMatch.group(1)?.trim();
            if (rawUid != null) {
              currentEntry!.uid = rawUid;
            }
          }

          continue;
        }

        final hasContent = contentLines.any((l) => l.trim().isNotEmpty);
        final dateMatch = _dateLinePattern.firstMatch(line);

        if (dateMatch != null && currentEntry!.date == null && !hasContent) {
          currentEntry!.date = _parseDateMatch(dateMatch);
        } else {
          contentLines.add(line);
        }
      }
    }

    finalizeDay();

    return days;
  }

  static DailyEntry _parseEntryHeader(String header) {
    final colonIndex = header.indexOf(':');
    if (colonIndex == -1) {
      return DailyEntry(type: EntryType.note, title: header.trim());
    }

    final prefix = header.substring(0, colonIndex).trim().toLowerCase();
    final title = header.substring(colonIndex + 1).trim();

    if (prefix == 'note') {
      return DailyEntry(type: EntryType.note, title: title);
    }

    if (prefix == 'todo') {
      return DailyEntry(
        type: EntryType.task,
        state: TodoState.todo,
        title: title,
      );
    }

    if (prefix == 'done') {
      return DailyEntry(
        type: EntryType.task,
        state: TodoState.done,
        title: title,
      );
    }

    return DailyEntry(type: EntryType.note, title: header.trim());
  }

  static DateTime? _parseDateMatch(RegExpMatch match) {
    final year = int.tryParse(match.group(1)!);
    final month = int.tryParse(match.group(2)!);
    final day = int.tryParse(match.group(3)!);
    final hour = match.group(4) != null ? int.tryParse(match.group(4)!) : 0;
    final minute = match.group(5) != null ? int.tryParse(match.group(5)!) : 0;

    if (year == null ||
        month == null ||
        day == null ||
        hour == null ||
        minute == null) {
      return null;
    }

    return DateTime(year, month, day, hour, minute);
  }

  static String serialize(
    String year,
    String month,
    List<Day> days, {
    DateTime Function()? now,
  }) {
    final preamble = "#+TITLE: $month, $year\n";
    final parts = <String>[];

    if (preamble.trim().isNotEmpty) {
      parts.add(preamble.trimRight());
      parts.add('');
    }

    for (final day in days) {
      for (final entry in day.entries) {
        entry.lastModified ??= (now ?? DateTime.now)();
      }
      parts.add(day.toString());
    }

    return '${parts.join('\n')}\n';
  }
}
