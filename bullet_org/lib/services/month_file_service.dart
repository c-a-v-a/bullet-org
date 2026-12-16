import 'dart:io';

import 'package:path/path.dart' as p;

class MonthFileService {
  static const List<String> _orderedMonths = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const List<String> _orderedWeekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  String monthNameForNumber(int monthNumber) => _orderedMonths[monthNumber - 1];
  String weekdayNameForNumber(int weekdayNumber) =>
      _orderedWeekdays[weekdayNumber - 1];

  String? normalizeMonthName(String rawName) {
    final lower = rawName.trim().toLowerCase();
    for (final month in _orderedMonths) {
      if (month.toLowerCase() == lower) {
        return month;
      }
    }
    return null;
  }

  String _buildDefaultMonthContent({
    required String monthName,
    required int year,
    required String weekdayName,
    required int dayOfMonth,
  }) {
    return '#+TITLE: $monthName, $year\n\n* $weekdayName, $dayOfMonth\n';
  }

  Future<File> ensureMonthFileExists({
    required Directory yearDir,
    required int year,
    required String monthName,
    required DateTime date,
  }) async {
    final monthFile = File(p.join(yearDir.path, '$monthName.org'));

    if (!await monthFile.exists()) {
      await monthFile.create(recursive: true);

      final content = _buildDefaultMonthContent(
        monthName: monthName,
        year: year,
        weekdayName: weekdayNameForNumber(date.weekday),
        dayOfMonth: date.day,
      );

      await monthFile.writeAsString(content);
    }

    return monthFile;
  }

  String buildDayHeading(DateTime date) {
    final weekday = weekdayNameForNumber(date.weekday);
    return '* $weekday, ${date.day}';
  }

  Future<File> ensureDayHeadingExists({
    required Directory yearDir,
    required String monthName,
    required DateTime date,
  }) async {
    final monthFile = File(p.join(yearDir.path, '$monthName.org'));

    if (!await monthFile.exists()) {
      return monthFile;
    }

    final heading = buildDayHeading(date);
    final content = await monthFile.readAsString();

    if (!content.contains(heading)) {
      await monthFile.writeAsString('$heading\n', mode: FileMode.append);
    }

    return monthFile;
  }

  List<String> sortMonthsChronologically(Set<String> months) {
    return _orderedMonths.where(months.contains).toList();
  }

  Future<String> readMonthFileContent({
    required Directory yearDir,
    required String monthName,
  }) async {
    final monthFile = File(p.join(yearDir.path, '$monthName.org'));

    if (!await monthFile.exists()) {
      return '';
    }

    return monthFile.readAsString();
  }

  Future<File> writeMonthFileContent({
    required Directory yearDir,
    required String monthName,
    required String content,
  }) async {
    final monthFile = File(p.join(yearDir.path, '$monthName.org'));

    if (!await monthFile.exists()) {
      await monthFile.create(recursive: true);
    }
    return monthFile.writeAsString(content, mode: FileMode.write);
  }
}
