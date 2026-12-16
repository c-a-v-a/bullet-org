import 'package:bullet_org/ui/dialogs/edit_daily_entry_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:org_parser/org_parser.dart';

class DailyEntriesCard extends StatelessWidget {
  const DailyEntriesCard({
    super.key,
    required this.entry,
    required this.onSave,
    this.onDelete,
  });

  final DailyEntry entry;
  final ValueChanged<DailyEntry> onSave;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final isTask = entry.type == EntryType.task;
    final isDone = isTask && entry.state == TodoState.done;
    final subtitleText = _buildSubtitle();

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: _buildLeadingIcon(isTask, isDone),
        title: Text(
          entry.title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            decoration: isDone ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: subtitleText != null
            ? Text(subtitleText, maxLines: 3, overflow: TextOverflow.ellipsis)
            : null,
        onTap: () => _showEditDialog(context),
        onLongPress: onDelete != null ? () => _showDeleteDialog(context) : null,
      ),
    );
  }

  void _toggleTaskState(bool isDone) {
    final nextState = isDone ? TodoState.todo : TodoState.done;
    final updated = DailyEntry(
      uid: entry.uid,
      type: entry.type,
      title: entry.title,
      state: nextState,
      content: entry.content,
      date: entry.date,
      calendarId: entry.calendarId,
      lastModified: DateTime.now().toUtc(),
    );
    onSave.call(updated);
  }

  Future<void> _showEditDialog(BuildContext context) async {
    final updated = await showDialog<DailyEntry>(
      context: context,
      builder: (dialogContext) => EditDailyEntryDialog(entry: entry),
    );

    if (updated != null) {
      onSave.call(updated);
    }
  }

  Future<void> _showDeleteDialog(BuildContext context) async {
    final isTask = entry.type == EntryType.task;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isTask ? 'Delete Task' : 'Delete Note'),
        content: Text('Are you sure you want to delete "${entry.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      onDelete?.call();
    }
  }

  Widget _buildLeadingIcon(bool isTask, bool isDone) {
    if (!isTask) {
      return const Padding(
        padding: EdgeInsets.all(8.0),
        child: Icon(Icons.notes),
      );
    }

    return IconButton(
      icon: Icon(isDone ? Icons.check_box : Icons.check_box_outline_blank),
      onPressed: () => _toggleTaskState(isDone),
    );
  }

  String? _buildSubtitle() {
    final parts = <String>[];

    if (entry.date != null) {
      parts.add(_formatDate(entry.date!));
    }

    if (entry.content != null && entry.content!.trim().isNotEmpty) {
      parts.add(entry.content!.trim());
    }

    if (parts.isEmpty) {
      return null;
    }

    return parts.join('\n');
  }

  String _formatDate(DateTime date) {
    final List<String> monthShortNames = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final monthName = monthShortNames[date.month - 1];
    final datePart = '$monthName ${date.day}, ${date.year}';
    final hasTime = date.hour != 0 || date.minute != 0;

    if (hasTime) {
      final hh = date.hour.toString().padLeft(2, '0');
      final mm = date.minute.toString().padLeft(2, '0');
      return '$datePart, $hh:$mm';
    }

    return datePart;
  }
}