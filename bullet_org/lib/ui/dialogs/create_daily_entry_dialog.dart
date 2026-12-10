import 'package:bullet_org/models/daily_entry.dart';
import 'package:bullet_org/services/daily_entry_builder_service.dart';
import 'package:material_ui/material_ui.dart';

class CreateDailyEntryDialog extends StatefulWidget {
  const CreateDailyEntryDialog({
    super.key,
    this.initialType = EntryType.task,
    this.initialDate,
    this.allowTypeSwitch = true,
  });

  final EntryType initialType;
  final DateTime? initialDate;
  final bool allowTypeSwitch;

  @override
  State<CreateDailyEntryDialog> createState() => _CreateDailyEntryDialogState();
}

class _CreateDailyEntryDialogState extends State<CreateDailyEntryDialog> {
  final DailyEntryBuilderService _entryService = DailyEntryBuilderService();
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;

  late EntryType _selectedType;
  late TodoState _selectedState;
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _contentController = TextEditingController();
    _selectedType = widget.initialType;
    _selectedState = TodoState.todo;
    _selectedDate = widget.initialDate;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickDateFromCalendar() async {
    final now = DateTime.now();
    final initial = _selectedDate ?? now;

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1970),
      lastDate: DateTime(2100),
    );

    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _selectedDate?.hour ?? 0,
        minute: _selectedDate?.minute ?? 0,
      ),
    );

    if (!mounted) return;

    setState(() {
      _selectedDate = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? 0,
        pickedTime?.minute ?? 0,
      );
    });
  }

  String _formatPickerDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    final hasTime = date.hour != 0 || date.minute != 0;
    if (hasTime) {
      final hh = date.hour.toString().padLeft(2, '0');
      final mm = date.minute.toString().padLeft(2, '0');
      return '$y-$m-$d $hh:$mm';
    }
    return '$y-$m-$d';
  }

  void _create() {
    final trimmedTitle = _titleController.text.trim();
    if (trimmedTitle.isEmpty) return;

    final DailyEntry newEntry = switch (_selectedType) {
      EntryType.note => _entryService.createNote(
          title: trimmedTitle,
          content: _contentController.text,
          date: _selectedDate,
        ),
      EntryType.task => _entryService.createTask(
          title: trimmedTitle,
          state: _selectedState,
          content: _contentController.text,
          date: _selectedDate,
        ),
    };

    Navigator.of(context).pop(newEntry);
  }

  @override
  Widget build(BuildContext context) {
    final isTask = _selectedType == EntryType.task;

    return AlertDialog(
      title: Text(isTask ? 'New Task' : 'New Note'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.allowTypeSwitch) ...[
              SegmentedButton<EntryType>(
                segments: const [
                  ButtonSegment<EntryType>(
                    value: EntryType.task,
                    label: Text('Task'),
                    icon: Icon(Icons.check_box_outlined),
                  ),
                  ButtonSegment<EntryType>(
                    value: EntryType.note,
                    label: Text('Note'),
                    icon: Icon(Icons.notes),
                  ),
                ],
                selected: <EntryType>{_selectedType},
                onSelectionChanged: (Set<EntryType> selection) {
                  setState(() => _selectedType = selection.first);
                },
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _titleController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.next,
            ),
            if (isTask) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<TodoState>(
                initialValue: _selectedState,
                decoration: const InputDecoration(
                  labelText: 'Status',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: TodoState.todo,
                    child: Text('TODO'),
                  ),
                  DropdownMenuItem(
                    value: TodoState.done,
                    child: Text('DONE'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _selectedState = value);
                  }
                },
              ),
            ],
            const SizedBox(height: 12),
            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Date',
                border: OutlineInputBorder(),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _selectedDate != null
                          ? _formatPickerDate(_selectedDate!)
                          : 'No date set',
                    ),
                  ),
                  if (_selectedDate != null)
                    IconButton(
                      icon: const Icon(Icons.clear),
                      tooltip: 'Clear date',
                      onPressed: () => setState(() => _selectedDate = null),
                    ),
                  IconButton(
                    icon: const Icon(Icons.calendar_month),
                    tooltip: 'Pick date',
                    onPressed: _pickDateFromCalendar,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _contentController,
              decoration: const InputDecoration(
                labelText: 'Content',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
              minLines: 4,
              maxLines: 8,
              keyboardType: TextInputType.multiline,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _create,
          child: const Text('Add'),
        ),
      ],
    );
  }
}