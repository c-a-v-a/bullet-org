import 'package:googleapis/calendar/v3.dart' as cal;
import 'package:http/http.dart' as http;
import 'package:org_parser/org_parser.dart';

class CalendarSyncService {
  CalendarSyncService({
    http.Client? authClient,
    this.calendarId = 'primary',
    this.defaultTimedDuration = const Duration(hours: 1),
  }) : _api = authClient != null ? cal.CalendarApi(authClient) : null;

  final String calendarId;
  final Duration defaultTimedDuration;
  cal.CalendarApi? _api;

  void updateAuthClient(http.Client? authClient) {
    _api = authClient != null ? cal.CalendarApi(authClient) : null;
  }

  bool get isEnabled => _api != null;

  Future<bool> syncTask(
    DailyEntry entry, {
    DateTime? previousDate,
    bool titleChanged = false,
    bool dateChanged = false,
  }) async {
    if (entry.type != EntryType.task) {
      return false;
    }

    final api = _api;
    if (api == null) {
      return false;
    }

    if (entry.date == null || entry.state == TodoState.done) {
      return deleteTaskEvent(entry);
    }

    final existingEventId = entry.calendarId?.trim();
    if (existingEventId == null || existingEventId.isEmpty) {
      final created = await api.events.insert(
        _buildEvent(entry.title, entry.date!),
        calendarId,
      );
      final eventId = created.id;

      if (eventId != null && eventId.isNotEmpty) {
        entry.calendarId = eventId;
        return true;
      }

      return false;
    }

    if (!titleChanged && !dateChanged && previousDate == null) {
      return false;
    }

    final patchEvent = cal.Event();

    if (titleChanged) {
      patchEvent.summary = entry.title.trim();
    }

    if (dateChanged || previousDate != null) {
      final startEnd = _buildEventTimes(entry.date!);
      patchEvent.start = startEnd.start;
      patchEvent.end = startEnd.end;
    }

    await api.events.patch(patchEvent, calendarId, existingEventId);

    return true;
  }

  Future<bool> deleteTaskEvent(DailyEntry entry) async {
    if (entry.type != EntryType.task) {
      return false;
    }

    final eventId = entry.calendarId?.trim();
    if (eventId == null || eventId.isEmpty) {
      return false;
    }

    final api = _api;
    if (api == null) {
      return false;
    }

    try {
      await api.events.delete(calendarId, eventId);
    } on cal.DetailedApiRequestError catch (e) {
      if (e.status != 404 && e.status != 410) {
        rethrow;
      }
    }

    entry.calendarId = null;

    return true;
  }

  cal.Event _buildEvent(String title, DateTime date) {
    final times = _buildEventTimes(date);

    return cal.Event(summary: title.trim(), start: times.start, end: times.end);
  }

  // Parse time and duration for google calendar
  ({cal.EventDateTime start, cal.EventDateTime end}) _buildEventTimes(
    DateTime date,
  ) {
    final hasTime = date.hour != 0 || date.minute != 0 || date.second != 0;

    if (!hasTime) {
      final startDate = DateTime(date.year, date.month, date.day);
      final endDate = startDate.add(const Duration(days: 1));

      return (
        start: cal.EventDateTime(date: startDate),
        end: cal.EventDateTime(date: endDate),
      );
    }

    final localStart = date.isUtc ? date.toLocal() : date;
    final localEnd = localStart.add(defaultTimedDuration);

    return (
      start: cal.EventDateTime(dateTime: localStart.toUtc()),
      end: cal.EventDateTime(dateTime: localEnd.toUtc()),
    );
  }
}
