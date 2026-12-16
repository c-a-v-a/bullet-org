enum EntryType { note, task }

enum TodoState { todo, done }

class DailyEntry {
  EntryType type;
  String title;
  TodoState? state;
  String? content;
  DateTime? date;
  String? calendarId;
  DateTime? lastModified;

  DailyEntry({
    required this.type,
    required this.title,
    this.state,
    this.content,
    this.date,
    this.calendarId,
    this.lastModified,
  });

  /// Formats [entry] with a guaranteed [lastModified] timestamp (generating
  /// one if null) so serialization and sync metadata stay in sync.
  String toOrgString({DateTime Function()? now}) {
    final effectiveLastModified = lastModified ?? (now ?? DateTime.now)();
    lastModified = effectiveLastModified;

    final header = switch (type) {
      EntryType.note => '** Note: $title',
      EntryType.task =>
        '** ${(state ?? TodoState.todo) == TodoState.done ? 'DONE' : 'TODO'}: $title',
    };

    final parts = <String>[header];

    if (date != null) {
      parts.add(_formatOrgDate(date!));
    }

    final propertyLines = <String>[];
    final trimmedCalendarId = calendarId?.trim();
    if (type == EntryType.task &&
        trimmedCalendarId != null &&
        trimmedCalendarId.isNotEmpty) {
      propertyLines.add(':CALENDAR_ID: $trimmedCalendarId');
    }

    propertyLines.add(
      ':LAST_MODIFIED: ${effectiveLastModified.toUtc().toIso8601String()}',
    );

    parts.add(':PROPERTIES:');
    parts.addAll(propertyLines);
    parts.add(':END:');

    if (content != null && content!.isNotEmpty) {
      parts.add(content!);
    }

    return "${parts.join('\n')}\n";
  }

  @override
  String toString() => toOrgString();

  // Processing for custom org formatting
  static String _formatOrgDate(DateTime date) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    final w = weekdays[date.weekday - 1];
    final hasTime = date.hour != 0 || date.minute != 0;

    if (hasTime) {
      final hh = date.hour.toString().padLeft(2, '0');
      final mm = date.minute.toString().padLeft(2, '0');
      return '<$y-$m-$d $hh:$mm $w>';
    }

    return '<$y-$m-$d $w>';
  }
}
