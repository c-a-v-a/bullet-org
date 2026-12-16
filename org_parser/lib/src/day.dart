import 'package:org_parser/src/daily_entry.dart';

class Day {
  Day(String label) : _label = label;

  final String _label;
  final List<DailyEntry> _entries = [];

  List<DailyEntry> get entries => _entries;
  String get label => _label;

  void addEntry(DailyEntry entry) => entries.add(entry);

  @override
  String toString() {
    final parts = <String>['* $_label'];

    for (final entry in _entries) {
      parts.add(entry.toString());
    }

    return "${parts.join('\n')}\n";
  }
}
