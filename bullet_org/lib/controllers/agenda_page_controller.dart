import 'package:bullet_org/services/agenda_service.dart';
import 'package:bullet_org/stores/entry_archive_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:org_parser/org_parser.dart';

enum AgendaScope { daily, weekly, monthly }

class AgendaPageController extends ChangeNotifier {
  AgendaPageController({
    required this._store,
    required this._fallbackYear,
    required this._fallbackMonth,
    AgendaService? agendaService,
  })  : _agendaService = agendaService ?? AgendaService() {
    _store.addListener(_handleStoreChanged);
  }

  final EntryArchiveStore _store;
  final String _fallbackYear;
  final String _fallbackMonth;
  final AgendaService _agendaService;

  AgendaScope _selectedScope = AgendaScope.daily;
  bool _isSaving = false;
  String? _errorMessage;

  AgendaScope get selectedScope => _selectedScope;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;

  List<DailyEntry> get dailyTasks => _agendaService.agendaToday(_store.archive);
  List<DailyEntry> get weeklyTasks =>
      _agendaService.agendaCurrentWeek(_store.archive);
  List<DailyEntry> get monthlyTasks =>
      _agendaService.agendaCurrentMonth(_store.archive);

  List<DailyEntry> get tasksForSelectedScope {
    switch (_selectedScope) {
      case AgendaScope.daily:
        return dailyTasks;
      case AgendaScope.weekly:
        return weeklyTasks;
      case AgendaScope.monthly:
        return monthlyTasks;
    }
  }

  void selectScope(AgendaScope scope) {
    if (_selectedScope == scope) return;

    _selectedScope = scope;

    notifyListeners();
  }

  Future<void> saveEntry(DailyEntry target, DailyEntry updated) async {
    _isSaving = true;
    _errorMessage = null;

    notifyListeners();

    target.title = updated.title;
    target.state = updated.state;
    target.date = updated.date;
    target.content = updated.content;

    final location =
        _findArchiveLocationForEntry(target) ??
        (year: _fallbackYear, month: _fallbackMonth);

    try {
      await _store.updateEntry(
        year: location.year,
        month: location.month,
        entry: target,
      );
    } catch (e) {
      _errorMessage = 'Failed to update task: $e';

      rethrow;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  ({String year, String month})? _findArchiveLocationForEntry(
    DailyEntry target,
  ) {
    for (final yearEntry in _store.archive.entries) {
      for (final monthEntry in yearEntry.value.entries) {
        for (final day in monthEntry.value) {
          if (identical(day, target) || day.entries.contains(target)) {
            return (year: yearEntry.key, month: monthEntry.key);
          }
        }
      }
    }
    return null;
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