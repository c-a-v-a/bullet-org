import 'dart:io';
import 'package:bullet_org/models/daily_entry.dart';
import 'package:bullet_org/models/day.dart';
import 'package:bullet_org/services/calendar_sync_service.dart';
import 'package:bullet_org/services/file_sync_service.dart';
import 'package:bullet_org/services/month_file_parser_service.dart';
import 'package:bullet_org/services/month_file_service.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:material_ui/material_ui.dart';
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

class EntryArchiveController extends ChangeNotifier {
  EntryArchive _data = {};

  EntryArchiveController({
    required this._fileSyncService,
    http.Client? googleAuthClient,
    CalendarSyncService? calendarSyncService,
  })  : _calendarSyncService = calendarSyncService ?? CalendarSyncService(authClient: googleAuthClient);

  // Services
  final FileSyncService _fileSyncService;
  final CalendarSyncService _calendarSyncService;
  final MonthFileService _monthFileService = MonthFileService();

  final Map<int, _EntrySnapshot> _entrySnapshots = {};

  final RegExp _yearPattern = RegExp(r'^\d{4}$');
  bool _shouldSync = true;

  bool _isLoading = false;
  bool _hasLoaded = false;
  Future<void>? _loadingFuture;
  String? _error;

  EntryArchive get archive => _data;
  List<String> get years => List.unmodifiable(_data.keys);
  List<String> monthsForYear(String year) => List.unmodifiable(_data[year]?.keys ?? const []);
  List<Day> daysForMonth(String year, String month) => List.unmodifiable(_data[year]?[month] ?? const <Day>[]);

  Day? today() {
    final targetDate = DateTime.now();
    final year = targetDate.year.toString();
    final month = _monthFileService.monthNameForNumber(targetDate.month);
    final weekday = _monthFileService.weekdayNameForNumber(targetDate.weekday);
    final expectedLabel = '$weekday, ${targetDate.day}';

    final days = daysForMonth(year, month);

    for (final day in days) {
      if (day.label.trim().toLowerCase() == expectedLabel.toLowerCase()) {
        return day;
      }
    }

    return null;
  }

  bool get isLoading => _isLoading;
  String? get error => _error;

  // For updating calendar entries
  void _recordSnapshot(DailyEntry entry) {
    _entrySnapshots[identityHashCode(entry)] = _EntrySnapshot(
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

  // Update helper
  bool _datesEqual(DateTime? a, DateTime? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    return a.isAtSameMomentAs(b);
  }

  // Sync tasks to calendar if they have a date field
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

  // Load data (the sync with server is called by proxy in the _loadArchive)
  Future<void> loadData() {
    if (_hasLoaded) return Future.value();
    if (_loadingFuture != null) return _loadingFuture!;

    _loadingFuture = _loadArchive();

    return _loadingFuture!;
  }

  Future<void> _loadArchive() async {
    _isLoading = true;
    _error = null;

    notifyListeners();

    try {
      _shouldSync = await _fileSyncService.syncAll();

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
            foundYears.add(p.basename(entity.path));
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
            if (entry is File && p.extension(entry.path).toLowerCase() == '.org') {
              monthSet.add(p.basenameWithoutExtension(entry.path));
            }
          }
        }

        final sortedMonths = _monthFileService.sortMonthsChronologically(monthSet);
        final monthsMap = <String, List<Day>>{};

        for (final month in sortedMonths) {
          final content = await _monthFileService.readMonthFileContent(
            yearDir: yearDir,
            monthName: month,
          );
          monthsMap[month] = MonthFileParserService.deserialize(content);
        }

        yearMonthData[year] = monthsMap;
      }

      _data = yearMonthData;
      _rebuildSnapshots();

      if (_calendarSyncService.isEnabled) {
        await _syncAllLoadedTasks();
      }
    } catch (e) {
      _error = 'Failed to load: $e';
    } finally {
      _isLoading = false;
      _hasLoaded = true;
      _loadingFuture = null;

      notifyListeners();
    }
  }

  Future<void> saveMonth({ required String year, required String month }) async {
    final days = daysForMonth(year, month);
    final serialized = MonthFileParserService.serialize(year, month, days);

    try {
      final rootDir = await getApplicationDocumentsDirectory();
      final yearDir = Directory(p.join(rootDir.path, year));

      await _monthFileService.writeMonthFileContent(
        yearDir: yearDir,
        monthName: month,
        content: serialized,
      );

      if (_shouldSync) {
        await _fileSyncService.pushMonth(
          year: year,
          month: month,
        );
      }

      _error = null;

      notifyListeners();
    } catch (e) {
      _error = 'Failed to save $month $year: $e';

      notifyListeners();
      rethrow;
    }
  }

  // Add new entry and sync it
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

    await saveMonth(
      year: year,
      month: month,
    );
  }

  // Update entry and sync it
  Future<void> updateEntry({
    required String year,
    required String month,
    required DailyEntry entry,
  }) async {
    final snap = _entrySnapshots[identityHashCode(entry)];
    final titleChanged = snap == null ? true : snap.title != entry.title;
    final dateChanged = snap == null ? true : !_datesEqual(snap.date, entry.date);

    if (entry.type == EntryType.task) {
      await _calendarSyncService.syncTask(
        entry,
        previousDate: snap?.date,
        titleChanged: titleChanged,
        dateChanged: dateChanged,
      );
    }

    _recordSnapshot(entry);
    await saveMonth(
      year: year,
      month: month,
    );
  }

  // Delete entry and sync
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

    _entrySnapshots.remove(identityHashCode(entry));
    await saveMonth(
      year: year,
      month: month,
    );
    return true;
  }
}