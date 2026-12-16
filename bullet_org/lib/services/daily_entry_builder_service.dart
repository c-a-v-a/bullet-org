import 'package:org_parser/org_parser.dart';

class DailyEntryBuilderService {
  DailyEntry createNote({
    required String title,
    String? content,
    DateTime? date,
  }) {
    final normalizedContent = content != null && content.trim().isNotEmpty
        ? content
        : null;

    return DailyEntry(
      type: EntryType.note,
      title: title.trim(),
      state: null,
      content: normalizedContent,
      date: date,
    );
  }

  DailyEntry createTask({
    required String title,
    TodoState state = TodoState.todo,
    String? content,
    DateTime? date,
  }) {
    final normalizedContent = content != null && content.trim().isNotEmpty
        ? content
        : null;

    return DailyEntry(
      type: EntryType.task,
      title: title.trim(),
      state: state,
      content: normalizedContent,
      date: date,
    );
  }
}
