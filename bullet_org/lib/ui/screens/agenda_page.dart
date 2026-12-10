import 'package:bullet_org/controllers/entry_archive_controller.dart';
import 'package:bullet_org/services/agenda_service.dart';
import 'package:bullet_org/ui/widgets/daily_entries_card.dart';
import 'package:material_ui/material_ui.dart';

enum AgendaScope { daily, weekly, monthly }

class AgendaPage extends StatefulWidget {
  const AgendaPage({
    super.key,
    required this.controller,
    required this.year,
    required this.month
  });

  final EntryArchiveController controller;
  final String year;
  final String month;

  @override
  State<AgendaPage> createState() => _AgendaPageState();
}

class _AgendaPageState extends State<AgendaPage> {
  AgendaScope _selectedScope = AgendaScope.daily;
  final AgendaService _agendaService = AgendaService();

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
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Agenda'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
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
                ],
                selected: <AgendaScope>{_selectedScope},
                onSelectionChanged: (Set<AgendaScope> selection) {
                  setState(() {
                    _selectedScope = selection.first;
                  });
                },
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) => _buildScopeView(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScopeView() {
    switch (_selectedScope) {
      case AgendaScope.daily:
        return _buildDailyAgenda();
      case AgendaScope.weekly:
        return _buildWeeklyAgenda();
      case AgendaScope.monthly:
        return const Center(child: Text('Monthly Agenda View'));
    }
  }

  Widget _buildDailyAgenda() {
    final tasks = _agendaService.agendaToday(widget.controller.archive);

    if (tasks.isEmpty) {
      return const Center(child: Text('No tasks scheduled for today.'));
    }

    final List<Widget> items = [];

    for (final task in tasks) {
      items.add(DailyEntriesCard(
        entry: task,
        onSave: (updated) async {
          setState(() {
            task.title = updated.title;
            task.state = updated.state;
            task.date = updated.date;
            task.content = updated.content;
          });

          await widget.controller.updateEntry(
            year: widget.year,
            month: widget.month,
            entry: task
          );
        },
      ));
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: items,
    );
  }

  Widget _buildWeeklyAgenda() {
    final tasks = _agendaService.agendaWeek(widget.controller.archive);

    if (tasks.isEmpty) {
      return const Center(child: Text('No tasks scheduled for the next 7 days.'));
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

      items.add(DailyEntriesCard(
        entry: task,
        onSave: (updated) async {
          setState(() {
            task.title = updated.title;
            task.state = updated.state;
            task.date = updated.date;
            task.content = updated.content;
          });

          await widget.controller.updateEntry(
            year: widget.year,
            month: widget.month,
            entry: task
          );
        }
      ));
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: items,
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
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(width: 8),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}