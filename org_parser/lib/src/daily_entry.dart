enum EntryType { note, task }

enum TodoState { todo, done }

class DailyEntry {
  String uid;
  EntryType type;
  String title;
  TodoState? state;
  String? content;
  DateTime? date;
  String? calendarId;
  DateTime? lastModified;

  DailyEntry({
    String? uid,
    required this.type,
    required this.title,
    this.state,
    this.content,
    this.date,
    this.calendarId,
    this.lastModified,
  }) : uid = (uid != null && uid.trim().isNotEmpty)
           ? uid.trim()
           : _generateUid();

  static String _generateUid() {
    final micros = DateTime.now().toUtc().microsecondsSinceEpoch.toRadixString(
      36,
    );
    final hash = Object().hashCode.toRadixString(36);
    return '$micros-$hash';
  }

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

    final propertyLines = <String>[':UID: $uid'];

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
