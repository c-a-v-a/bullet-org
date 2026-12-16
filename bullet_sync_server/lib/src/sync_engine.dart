import 'package:bullet_sync_server/src/sync_protocol.dart';
import 'package:org_parser/org_parser.dart';

class SyncMergeResult {
  SyncMergeResult({required this.mergedArchive, required this.tombstones});

  final EntryArchive mergedArchive;
  final Map<String, DateTime> tombstones;
}

class SyncEngine {
  String entryKey({
    required DailyEntry entry,
  }) {
    return entry.uid;
  }

  SyncMergeResult mergeArchives({
    required EntryArchive targetArchive,
    required EntryArchive sourceArchive,
    required Map<String, DateTime> tombstones,
    bool preferSourceOnTie = false,
  }) {
    final merged = _cloneArchive(targetArchive);
    final updatedTombstones = Map<String, DateTime>.from(tombstones);

    final allKeys =
        <
          ({
            String year,
            String month,
            String dayLabel,
            DailyEntry entry,
            bool fromSource,
          })
        >{};

    void collectFrom(EntryArchive archive, {required bool fromSource}) {
      for (final yearEntry in archive.entries) {
        final year = yearEntry.key;
        for (final monthEntry in yearEntry.value.entries) {
          final month = monthEntry.key;
          for (final day in monthEntry.value) {
            for (final entry in day.entries) {
              allKeys.add((
                year: year,
                month: month,
                dayLabel: day.label,
                entry: entry,
                fromSource: fromSource,
              ));
            }
          }
        }
      }
    }

    collectFrom(merged, fromSource: false);
    collectFrom(sourceArchive, fromSource: true);

    final winnersByKey =
        <
          String,
          ({String year, String month, String dayLabel, DailyEntry entry})
        >{};

    for (final item in allKeys) {
      final key = entryKey(entry: item.entry);

      final entryMod =
          item.entry.lastModified ?? DateTime.fromMillisecondsSinceEpoch(0);
      final deletedAt = updatedTombstones[key];

      if (deletedAt != null && !entryMod.isAfter(deletedAt)) {
        continue;
      }

      if (deletedAt != null && entryMod.isAfter(deletedAt)) {
        updatedTombstones.remove(key);
      }

      final existingWinner = winnersByKey[key];
      if (existingWinner == null) {
        winnersByKey[key] = (
          year: item.year,
          month: item.month,
          dayLabel: item.dayLabel,
          entry: _cloneEntry(item.entry),
        );
      } else {
        final winnerMod =
            existingWinner.entry.lastModified ??
            DateTime.fromMillisecondsSinceEpoch(0);

        final shouldReplace =
            entryMod.isAfter(winnerMod) ||
            (entryMod.isAtSameMomentAs(winnerMod) &&
                item.fromSource &&
                preferSourceOnTie);

        if (shouldReplace) {
          winnersByKey[key] = (
            year: item.year,
            month: item.month,
            dayLabel: item.dayLabel,
            entry: _cloneEntry(item.entry),
          );
        }
      }
    }

    final rebuilt = <String, Map<String, List<Day>>>{};
    for (final win in winnersByKey.values) {
      final monthsMap = rebuilt.putIfAbsent(win.year, () => {});
      final daysList = monthsMap.putIfAbsent(win.month, () => []);
      var day = daysList.cast<Day?>().firstWhere(
        (d) => d?.label == win.dayLabel,
        orElse: () => null,
      );
      if (day == null) {
        day = Day(win.dayLabel);
        daysList.add(day);
      }
      day.addEntry(win.entry);
    }

    return SyncMergeResult(
      mergedArchive: rebuilt,
      tombstones: updatedTombstones,
    );
  }

  EntryArchive _cloneArchive(EntryArchive source) {
    final copy = <String, Map<String, List<Day>>>{};
    for (final yearEntry in source.entries) {
      final monthCopy = <String, List<Day>>{};
      for (final monthEntry in yearEntry.value.entries) {
        monthCopy[monthEntry.key] = monthEntry.value.map((day) {
          final d = Day(day.label);
          for (final e in day.entries) {
            d.addEntry(_cloneEntry(e));
          }
          return d;
        }).toList();
      }
      copy[yearEntry.key] = monthCopy;
    }
    return copy;
  }

  DailyEntry _cloneEntry(DailyEntry e) => DailyEntry(
    type: e.type,
    title: e.title,
    state: e.state,
    content: e.content,
    date: e.date,
    calendarId: e.calendarId,
    lastModified: e.lastModified,
    uid: e.uid
  );
}
