import 'dart:convert';

import 'package:org_parser/org_parser.dart';

typedef EntryArchive = Map<String, Map<String, List<Day>>>;

enum InitialSyncMode { pull, push }

class SyncEnvelope {
  SyncEnvelope({required this.type, required this.payload});

  final String type;
  final Map<String, dynamic> payload;

  String toJsonString() => jsonEncode({'type': type, 'payload': payload});

  static SyncEnvelope fromJsonString(String raw) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return SyncEnvelope(
      type: decoded['type'] as String,
      payload: (decoded['payload'] as Map<String, dynamic>?) ?? const {},
    );
  }
}

Map<String, dynamic> serializeArchive(EntryArchive archive) {
  final result = <String, dynamic>{};
  for (final yearEntry in archive.entries) {
    final monthsJson = <String, dynamic>{};
    for (final monthEntry in yearEntry.value.entries) {
      monthsJson[monthEntry.key] = monthEntry.value.map(dayToJson).toList();
    }
    result[yearEntry.key] = monthsJson;
  }
  return result;
}

EntryArchive deserializeArchive(Map<String, dynamic> json) {
  final result = <String, Map<String, List<Day>>>{};
  for (final yearEntry in json.entries) {
    final monthsMap = <String, List<Day>>{};
    final rawMonths = (yearEntry.value as Map<String, dynamic>?) ?? const {};
    for (final monthEntry in rawMonths.entries) {
      final rawDays = (monthEntry.value as List<dynamic>?) ?? const [];
      monthsMap[monthEntry.key] = rawDays
          .map((d) => dayFromJson(d as Map<String, dynamic>))
          .toList();
    }
    result[yearEntry.key] = monthsMap;
  }
  return result;
}

Map<String, dynamic> dayToJson(Day day) => {
  'label': day.label,
  'entries': day.entries.map(entryToJson).toList(),
};

Day dayFromJson(Map<String, dynamic> json) {
  final day = Day(json['label'] as String);
  final rawEntries = (json['entries'] as List<dynamic>?) ?? const [];
  for (final item in rawEntries) {
    day.addEntry(entryFromJson(item as Map<String, dynamic>));
  }
  return day;
}

Map<String, dynamic> entryToJson(DailyEntry entry) => {
  'type': entry.type.name,
  'title': entry.title,
  'state': entry.state?.name,
  'content': entry.content,
  'date': entry.date?.toIso8601String(),
  'calendarId': entry.calendarId,
  'lastModified': entry.lastModified?.toIso8601String(),
  'uid': entry.uid,
};

DailyEntry entryFromJson(Map<String, dynamic> json) {
  final typeName = json['type'] as String? ?? 'note';
  final type = EntryType.values.firstWhere(
    (e) => e.name == typeName,
    orElse: () => EntryType.note,
  );

  final stateName = json['state'] as String?;
  final state = stateName == null
      ? null
      : TodoState.values.firstWhere(
          (s) => s.name == stateName,
          orElse: () => TodoState.todo,
        );

  final dateStr = json['date'] as String?;
  final modStr = json['lastModified'] as String?;

  return DailyEntry(
    type: type,
    title: json['title'] as String? ?? '',
    state: state,
    content: json['content'] as String?,
    date: dateStr != null ? DateTime.tryParse(dateStr) : null,
    calendarId: json['calendarId'] as String?,
    lastModified: modStr != null ? DateTime.tryParse(modStr) : null,
    uid: json['uid'] as String?,
  );
}
