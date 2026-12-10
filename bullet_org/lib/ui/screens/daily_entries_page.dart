import 'package:bullet_org/controllers/entry_archive_controller.dart';
import 'package:bullet_org/models/daily_entry.dart';
import 'package:bullet_org/models/day.dart';
import 'package:bullet_org/ui/dialogs/create_daily_entry_dialog.dart';
import 'package:bullet_org/ui/widgets/daily_entries_card.dart';
import 'package:material_ui/material_ui.dart';

class DailyEntriesPage extends StatefulWidget {
  const DailyEntriesPage({
    super.key,
    required this.day,
    required this.controller,
    required this.year,
    required this.month,
  });

  final Day? day;
  final EntryArchiveController controller;
  final String year;
  final String month;

  @override
  State<DailyEntriesPage> createState() => _DailyEntriesPageState();
}

class _DailyEntriesPageState extends State<DailyEntriesPage> {
  Future<void> _onFabPressed() async {
    final EntryType? chosenType = await showModalBottomSheet<EntryType>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.notes),
                title: const Text('Add Note'),
                onTap: () => Navigator.of(sheetContext).pop(EntryType.note),
              ),
              ListTile(
                leading: const Icon(Icons.check_box_outlined),
                title: const Text('Add Task'),
                onTap: () => Navigator.of(sheetContext).pop(EntryType.task),
              ),
            ],
          ),
        );
      },
    );

    if (chosenType == null || !mounted) return;

    final DailyEntry? createdEntry = await showDialog<DailyEntry>(
      context: context,
      builder: (dialogContext) => CreateDailyEntryDialog(
        initialType: chosenType,
        allowTypeSwitch: false,
      ),
    );

    if (createdEntry == null || !mounted) return;

    final targetDay = widget.day;
    if (targetDay == null) return;

    await widget.controller.addEntryToDay(
      year: widget.year,
      month: widget.month,
      day: targetDay,
      entry: createdEntry,
    );

    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final String title = widget.day?.label ?? 'Today';
    final List<DailyEntry> entries = widget.day?.entries ?? const <DailyEntry>[];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(title),
          ],
        ),
      ),
      floatingActionButton: widget.day != null
          ? FloatingActionButton(
              onPressed: _onFabPressed,
              tooltip: 'Add entry',
              child: const Icon(Icons.add),
            )
          : null,
      body: entries.isEmpty
          ? const Center(
              child: Text('No entries for this day yet.'),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = entries[index];
                return DailyEntriesCard(
                  entry: entry,
                  onSave: (updated) async {
                    setState(() {
                      entry.title = updated.title;
                      entry.state = updated.state;
                      entry.date = updated.date;
                      entry.content = updated.content;
                    });

                    await widget.controller.updateEntry(year: widget.year, month: widget.month, entry: entry);
                  },
                  onDelete: () async {
                    final targetDay = widget.day;
                    
                    if (targetDay == null) return;

                    await widget.controller.deleteEntry(
                      year: widget.year,
                      month: widget.month,
                      day: targetDay,
                      entry: entry
                    );

                    if (mounted) {
                      setState(() {});
                    }
                  },
                );
              },
            ),
    );
  }
}