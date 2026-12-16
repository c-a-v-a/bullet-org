import 'package:bullet_org/stores/entry_archive_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:org_parser/org_parser.dart';

class DailyEntriesPageController extends ChangeNotifier {
  DailyEntriesPageController({
    required this._store,
    required this._day,
    required this._year,
    required this._month,
  }) {
    _store.addListener(_handleStoreChanged);
  }

  final EntryArchiveStore _store;
  final Day? _day;
  final String _year;
  final String _month;

  bool _isMutating = false;
  String? _errorMessage;

  Day? get day => _day;
  String get title => _day?.label ?? 'Today';
  List<DailyEntry> get entries => _day?.entries ?? const <DailyEntry>[];
  bool get canAddEntry => _day != null;
  bool get isMutating => _isMutating;
  String? get errorMessage => _errorMessage;

  Future<bool> addEntry(DailyEntry entry) async {
    final targetDay = _day;
    if (targetDay == null) return false;

    return _runMutation(
      action: () => _store.addEntryToDay(
        year: _year,
        month: _month,
        day: targetDay,
        entry: entry,
      ),
      failurePrefix: 'Failed to add entry',
    );
  }

  Future<bool> saveEntry(DailyEntry target, DailyEntry updated) async {
    target.title = updated.title;
    target.state = updated.state;
    target.date = updated.date;
    target.content = updated.content;

    return _runMutation(
      action: () => _store.updateEntry(
        year: _year,
        month: _month,
        entry: target,
      ),
      failurePrefix: 'Failed to update entry',
    );
  }

  Future<bool> deleteEntry(DailyEntry entry) async {
    final targetDay = _day;
    if (targetDay == null) return false;

    return _runMutation(
      action: () async {
        await _store.deleteEntry(
          year: _year,
          month: _month,
          day: targetDay,
          entry: entry,
        );
      },
      failurePrefix: 'Failed to delete entry',
    );
  }

  Future<bool> _runMutation({
    required Future<void> Function() action,
    required String failurePrefix,
  }) async {
    _isMutating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await action();
      return true;
    } catch (e) {
      _errorMessage = '$failurePrefix: $e';
      return false;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }

  void _handleStoreChanged() {
    notifyListeners();
  }

  @override
  void dispose() {
    _store.removeListener(_handleStoreChanged);
    super.dispose();
  }
}