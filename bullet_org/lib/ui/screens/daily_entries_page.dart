import 'package:bullet_org/controllers/daily_entries_page_controller.dart';
import 'package:bullet_org/stores/entry_archive_store.dart';
import 'package:bullet_org/ui/dialogs/create_daily_entry_dialog.dart';
import 'package:bullet_org/ui/widgets/daily_entries_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:org_parser/org_parser.dart';

class DailyEntriesPage extends StatefulWidget {
  const DailyEntriesPage({
    super.key,
    required this.day,
    required this.store,
    required this.year,
    required this.month,
  });

  final Day? day;
  final EntryArchiveStore store;
  final String year;
  final String month;

  @override
  State<DailyEntriesPage> createState() => _DailyEntriesPageState();
}

class _DailyEntriesPageState extends State<DailyEntriesPage> {
  late final DailyEntriesPageController _controller;

  @override
  void initState() {
    super.initState();
    _controller = DailyEntriesPageController(
      store: widget.store,
      day: widget.day,
      year: widget.year,
      month: widget.month,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _showErrorSnackBar(String fallback) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_controller.errorMessage ?? fallback)),
    );
  }

  Future<void> _onFabPressed() async {
    if (!_controller.canAddEntry) return;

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

    final added = await _controller.addEntry(createdEntry);
    if (!added) {
      _showErrorSnackBar('Failed to add entry.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final entries = _controller.entries;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [Text(_controller.title)],
            ),
          ),
          floatingActionButton: _controller.canAddEntry
              ? FloatingActionButton(
                  onPressed: _controller.isMutating ? null : _onFabPressed,
                  tooltip: 'Add entry',
                  child: const Icon(Icons.add),
                )
              : null,
          body: entries.isEmpty
              ? const Center(child: Text('No entries for this day yet.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return DailyEntriesCard(
                      entry: entry,
                      onSave: (updated) async {
                        final saved = await _controller.saveEntry(
                          entry,
                          updated,
                        );
                        if (!saved) {
                          _showErrorSnackBar('Failed to update entry.');
                        }
                      },
                      onDelete: () async {
                        final deleted = await _controller.deleteEntry(entry);
                        if (!deleted) {
                          _showErrorSnackBar('Failed to delete entry.');
                        }
                      },
                    );
                  },
                ),
        );
      },
    );
  }
}
