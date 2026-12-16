import 'package:bullet_org/controllers/agenda_page_controller.dart';
import 'package:bullet_org/stores/entry_archive_store.dart';
import 'package:bullet_org/ui/widgets/daily_entries_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:org_parser/org_parser.dart';

class AgendaPage extends StatefulWidget {
  const AgendaPage({
    super.key,
    required this.store,
    required this.year,
    required this.month,
  });

  final EntryArchiveStore store;
  final String year;
  final String month;

  @override
  State<AgendaPage> createState() => _AgendaPageState();
}

class _AgendaPageState extends State<AgendaPage> {
  late final AgendaPageController _controller;

  static const List<String> _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  void initState() {
    super.initState();
    _controller = AgendaPageController(
      store: widget.store,
      fallbackYear: widget.year,
      fallbackMonth: widget.month,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: const Text('Agenda'), centerTitle: true),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 8.0,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<AgendaScope>(
                    segments: const [
                      ButtonSegment<AgendaScope>(
                        value: AgendaScope.daily,
                        label: Text('Daily'),
                      ),
                      ButtonSegment<AgendaScope>(
                        value: AgendaScope.weekly,
                        label: Text('Weekly'),
                      ),
                      ButtonSegment<AgendaScope>(
                        value: AgendaScope.monthly,
                        label: Text('Monthly'),
                      ),
                    ],
                    selected: <AgendaScope>{_controller.selectedScope},
                    onSelectionChanged: (Set<AgendaScope> selection) {
                      _controller.selectScope(selection.first);
                    },
                  ),
                ),
              ),
              const Divider(height: 1),
              Expanded(child: _buildScopeView()),
            ],
          ),
        );
      },
    );
  }

  Widget _buildScopeView() {
    switch (_controller.selectedScope) {
      case AgendaScope.daily:
        return _buildDailyAgenda();
      case AgendaScope.weekly:
        return _buildGroupedAgenda(
          tasks: _controller.weeklyTasks,
          emptyMessage: 'No tasks scheduled for this week.',
        );
      case AgendaScope.monthly:
        return _buildGroupedAgenda(
          tasks: _controller.monthlyTasks,
          emptyMessage: 'No tasks scheduled for this month.',
        );
    }
  }

  Widget _buildGroupedAgenda({
    required List<DailyEntry> tasks,
    required String emptyMessage,
  }) {
    if (tasks.isEmpty) {
      return Center(child: Text(emptyMessage));
    }

    final List<Widget> items = [];
    String? lastDayKey;

    for (final task in tasks) {
      final date = task.date!;
      final dayKey = '${date.year}-${date.month}-${date.day}';

      if (dayKey != lastDayKey) {
        lastDayKey = dayKey;
        items.add(_buildDaySeparator(date));
      }

      items.add(_buildEntryCard(task));
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: items,
    );
  }

  Widget _buildDailyAgenda() {
    final tasks = _controller.dailyTasks;

    if (tasks.isEmpty) {
      return const Center(child: Text('No tasks scheduled for today.'));
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [for (final task in tasks) _buildEntryCard(task)],
    );
  }

  Widget _buildEntryCard(DailyEntry task) {
    return DailyEntriesCard(
      entry: task,
      onSave: (updated) async {
        try {
          await _controller.saveEntry(task, updated);
        } catch (_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _controller.errorMessage ?? 'Failed to save task changes.',
              ),
            ),
          );
        }
      },
    );
  }

  Widget _buildDaySeparator(DateTime date) {
    final weekday = _weekdays[date.weekday - 1];
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final label = '$weekday $day.$month';

    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      child: Row(
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 8),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}
