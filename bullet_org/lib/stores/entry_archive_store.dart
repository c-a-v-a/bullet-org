import 'dart:io';

import 'package:bullet_org/services/calendar_sync_service.dart';
import 'package:bullet_org/services/month_file_service.dart';
import 'package:bullet_org/services/server_sync_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:org_parser/org_parser.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

typedef EntryArchive = Map<String, Map<String, List<Day>>>;

class _EntrySnapshot {
  _EntrySnapshot({
    required this.title,
    required this.date,
    required this.calendarId,
  });

  final String title;
  final DateTime? date;
  final String? calendarId;
}

class EntryArchiveStore extends ChangeNotifier {
  EntryArchiveStore({
    CalendarSyncService? calendarSyncService,
    MonthFileService? monthFileService,
    ServerSyncService? syncService,
  }) : _calendarSyncService = calendarSyncService ?? CalendarSyncService(),
       _monthFileService = monthFileService ?? MonthFileService(),
       _syncService = (syncService) ?? ServerSyncService() {
    _syncService.attachStore(this);
  }

  final CalendarSyncService _calendarSyncService;
  final MonthFileService _monthFileService;
  final ServerSyncService _syncService;

  final RegExp _yearPattern = RegExp(r'^\d{4}$');
  final Map<String, _EntrySnapshot> _entrySnapshots = {};

  EntryArchive _data = {};
  bool _isLoading = false;
  bool _hasLoaded = false;
  Future<void>? _loadingFuture;
  String? _error;

  // --- Read-only archive queries ---

  EntryArchive get archive => _data;
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  String? get error => _error;

  List<String> get years => List.unmodifiable(_data.keys);

  List<String> monthsForYear(String year) {
    return List.unmodifiable(_data[year]?.keys ?? const []);
  }

  List<Day> daysForMonth(String year, String month) {
    return List.unmodifiable(_data[year]?[month] ?? const <Day>[]);
  }

  Day? dayForDate(DateTime date) {
    final year = date.year.toString();
    final month = _monthFileService.monthNameForNumber(date.month);
    final weekday = _monthFileService.weekdayNameForNumber(date.weekday);
    final expectedLabel = '$weekday, ${date.day}';

    for (final day in daysForMonth(year, month)) {
      if (day.label.trim().toLowerCase() == expectedLabel.toLowerCase()) {
        return day;
      }
    }

    return null;
  }

  Day? today() => dayForDate(DateTime.now());

  // --- Snapshot & calendar sync helpers ---

  void _recordSnapshot(DailyEntry entry) {
    _entrySnapshots[entry.uid] = _EntrySnapshot(
      title: entry.title,
      date: entry.date,
      calendarId: entry.calendarId,
    );
  }

  void _rebuildSnapshots() {
    _entrySnapshots.clear();
    for (final yearMap in _data.values) {
      for (final dayList in yearMap.values) {
        for (final day in dayList) {
          for (final entry in day.entries) {
            _recordSnapshot(entry);
          }
        }
      }
    }
  }

  bool _datesEqual(DateTime? a, DateTime? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    return a.isAtSameMomentAs(b);
  }

  Future<void> _syncAllLoadedTasks() async {
    final touchedMonths = <({String year, String month})>{};

    for (final yearEntry in _data.entries) {
      final year = yearEntry.key;
      for (final monthEntry in yearEntry.value.entries) {
        final month = monthEntry.key;
        for (final day in monthEntry.value) {
          for (final entry in day.entries) {
            if (entry.type == EntryType.task && entry.date != null) {
              final changed = await _calendarSyncService.syncTask(
                entry,
                titleChanged: entry.calendarId == null,
                dateChanged: entry.calendarId == null,
              );
              if (changed) {
                touchedMonths.add((year: year, month: month));
              }
              _recordSnapshot(entry);
            }
          }
        }
      }
    }

    for (final m in touchedMonths) {
      await saveMonth(year: m.year, month: m.month);
    }
  }

  // --- Loading & persistence ---

  Future<void> loadData({bool forceReload = false}) {
    if (_hasLoaded && !forceReload) return Future.value();
    if (_loadingFuture != null && !forceReload) return _loadingFuture!;

    final future = _loadArchive();
    _loadingFuture = future;
    return future;
  }

  Future<void> _loadArchive() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final rootDir = await getApplicationDocumentsDirectory();
      final now = DateTime.now();
      final currentYear = now.year.toString();
      final currentMonth = _monthFileService.monthNameForNumber(now.month);
      final currentYearDir = Directory(p.join(rootDir.path, currentYear));

      if (!await currentYearDir.exists()) {
        await currentYearDir.create(recursive: true);
      }

      await _monthFileService.ensureMonthFileExists(
        yearDir: currentYearDir,
        year: now.year,
        monthName: currentMonth,
        date: now,
      );

      await _monthFileService.ensureDayHeadingExists(
        yearDir: currentYearDir,
        monthName: currentMonth,
        date: now,
      );

      final entries = await rootDir.list(followLinks: false).toList();
      final foundYears = <String>{};

      for (final entity in entries) {
        if (entity is Directory) {
          final folderName = p.basename(entity.path);
          if (_yearPattern.hasMatch(folderName)) {
            foundYears.add(folderName);
          }
        }
      }

      final sortedYears = foundYears.toList()..sort();
      final EntryArchive yearMonthData = {};

      for (final year in sortedYears) {
        final yearDir = Directory(p.join(rootDir.path, year));
        final monthSet = <String>{};

        if (await yearDir.exists()) {
          final yearEntries = await yearDir.list(recursive: false).toList();
          for (final entry in yearEntries) {
            if (entry is File &&
                p.extension(entry.path).toLowerCase() == '.org') {
              monthSet.add(p.basenameWithoutExtension(entry.path));
            }
          }
        }

        final sortedMonths = _monthFileService.sortMonthsChronologically(
          monthSet,
        );
        final monthsMap = <String, List<Day>>{};

        for (final month in sortedMonths) {
          final content = await _monthFileService.readMonthFileContent(
            yearDir: yearDir,
            monthName: month,
          );
          monthsMap[month] = Parser.deserialize(content);
        }

        yearMonthData[year] = monthsMap;
      }

      _data = yearMonthData;
      _hasLoaded = true;
      _rebuildSnapshots();

      if (_calendarSyncService.isEnabled) {
        await _syncAllLoadedTasks();
      }
    } catch (e) {
      _error = 'Failed to load: $e';
      rethrow;
    } finally {
      _isLoading = false;
      _loadingFuture = null;
      notifyListeners();
    }
  }

  Future<void> saveMonth({required String year, required String month}) async {
    final days = daysForMonth(year, month);
    final serialized = Parser.serialize(year, month, days);

    try {
      final rootDir = await getApplicationDocumentsDirectory();
      final yearDir = Directory(p.join(rootDir.path, year));

      await _monthFileService.writeMonthFileContent(
        yearDir: yearDir,
        monthName: month,
        content: serialized,
      );

      _error = null;
      notifyListeners();
    } catch (e) {
      _error = 'Failed to save $month $year: $e';
      notifyListeners();
      rethrow;
    }
  }

  // --- Entry mutations + calendar sync ---

  Future<void> addEntryToDay({
    required String year,
    required String month,
    required Day day,
    required DailyEntry entry,
  }) async {
    day.addEntry(entry);

    if (entry.type == EntryType.task && entry.date != null) {
      await _calendarSyncService.syncTask(
        entry,
        titleChanged: true,
        dateChanged: true,
      );
    }

    _recordSnapshot(entry);
    await saveMonth(year: year, month: month);

    _syncService.notifyEntryUpserted(
      year: year,
      month: month,
      dayLabel: day.label,
      entry: entry,
    );
  }

  Future<void> updateEntry({
    required String year,
    required String month,
    required DailyEntry entry,
  }) async {
    final snap = _entrySnapshots[entry.uid];
    final titleChanged = snap == null ? true : snap.title != entry.title;
    final dateChanged = snap == null
        ? true
        : !_datesEqual(snap.date, entry.date);

    if (entry.type == EntryType.task) {
      await _calendarSyncService.syncTask(
        entry,
        previousDate: snap?.date,
        titleChanged: titleChanged,
        dateChanged: dateChanged,
      );
    }

    _recordSnapshot(entry);
    await saveMonth(year: year, month: month);

    final dayLabel = _findDayLabelForEntry(
      year: year,
      month: month,
      entry: entry,
    );

    if (dayLabel != null) {
      _syncService.notifyEntryUpserted(
        year: year,
        month: month,
        dayLabel: dayLabel,
        entry: entry,
      );
    }

    notifyListeners();
  }

  Future<bool> deleteEntry({
    required String year,
    required String month,
    required Day day,
    required DailyEntry entry,
  }) async {
    final removed = day.entries.remove(entry);
    if (!removed) {
      return false;
    }

    if (entry.type == EntryType.task) {
      await _calendarSyncService.deleteTaskEvent(entry);
    }

    _entrySnapshots.remove(entry.uid);
    await saveMonth(year: year, month: month);

    _syncService.notifyEntryDeleted(
      year: year,
      month: month,
      dayLabel: day.label,
      entry: entry,
    );

    return true;
  }

  void replaceArchive(EntryArchive nextArchive) {
    _data = nextArchive;
    _rebuildSnapshots();
    notifyListeners();
  }

  String? _findDayLabelForEntry({
    required String year,
    required String month,
    required DailyEntry entry,
  }) {
    final days = _data[year]?[month];
    if (days == null) return null;
    for (final day in days) {
      if (day.entries.contains(entry)) {
        return day.label;
      }
    }
    return null;
  }
}
