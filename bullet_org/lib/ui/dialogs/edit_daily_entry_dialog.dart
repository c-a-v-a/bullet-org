import 'package:bullet_org/models/daily_entry.dart';
import 'package:material_ui/material_ui.dart';

class EditDailyEntryDialog extends StatefulWidget {
  const EditDailyEntryDialog({super.key, required this.entry});

  final DailyEntry entry;

  @override
  State<EditDailyEntryDialog> createState() => _EditDailyEntryDialogState();
}

class _EditDailyEntryDialogState extends State<EditDailyEntryDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late TodoState _selectedState;
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.entry.title);
    _contentController = TextEditingController(text: widget.entry.content ?? '');
    _selectedState = widget.entry.state ?? TodoState.todo;
    _selectedDate = widget.entry.date;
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

  void _save() {
    final trimmedTitle = _titleController.text.trim();
    if (trimmedTitle.isEmpty) return;

    final rawContent = _contentController.text;
    final hasContent = rawContent.trim().isNotEmpty;

    final updatedEntry = DailyEntry(
      type: widget.entry.type,
      title: trimmedTitle,
      state: widget.entry.type == EntryType.task ? _selectedState : null,
      date: _selectedDate,
      content: hasContent ? rawContent : null,
    );

    Navigator.of(context).pop(updatedEntry);
  }

  @override
  Widget build(BuildContext context) {
    final isTask = widget.entry.type == EntryType.task;

    return AlertDialog(
      title: Text(isTask ? 'Edit Task' : 'Edit Note'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _titleController,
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
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}