import 'dart:io';

import 'package:bullet_sync_server/src/sync_protocol.dart';
import 'package:org_parser/org_parser.dart';
import 'package:path/path.dart' as p;

class ArchiveStorage {
  ArchiveStorage({required this.rootDirectory});

  final Directory rootDirectory;
  static final RegExp _yearPattern = RegExp(r'^\d{4}$');

  Future<EntryArchive> loadArchive() async {
    if (!await rootDirectory.exists()) {
      await rootDirectory.create(recursive: true);
    }

    final archive = <String, Map<String, List<Day>>>{};
    final entities = await rootDirectory.list(followLinks: false).toList();

    final years = <String>[];
    for (final entity in entities) {
      if (entity is Directory) {
        final name = p.basename(entity.path);
        if (_yearPattern.hasMatch(name)) {
          years.add(name);
        }
      }
    }
    years.sort();

    for (final year in years) {
      final yearDir = Directory(p.join(rootDirectory.path, year));
      final files = await yearDir.list(recursive: false).toList();
      final monthsMap = <String, List<Day>>{};

      for (final file in files) {
        if (file is File && p.extension(file.path).toLowerCase() == '.org') {
          final month = p.basenameWithoutExtension(file.path);
          final content = await file.readAsString();
          monthsMap[month] = Parser.deserialize(content);
        }
      }

      archive[year] = monthsMap;
    }

    return archive;
  }

  Future<void> saveArchive(EntryArchive archive) async {
    if (!await rootDirectory.exists()) {
      await rootDirectory.create(recursive: true);
    }

    for (final yearEntry in archive.entries) {
      final year = yearEntry.key;
      final yearDir = Directory(p.join(rootDirectory.path, year));
      if (!await yearDir.exists()) {
        await yearDir.create(recursive: true);
      }

      for (final monthEntry in yearEntry.value.entries) {
        final month = monthEntry.key;
        final days = monthEntry.value;
        final serialized = Parser.serialize(year, month, days);
        final orgFile = File(p.join(yearDir.path, '$month.org'));
        await orgFile.writeAsString(serialized);
      }
    }
  }
}
