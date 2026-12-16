import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bullet_org/services/month_file_service.dart';
import 'package:bullet_org/stores/entry_archive_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:org_parser/org_parser.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

enum InitialSyncMode { pull, push }

enum SyncConnectionState { disconnected, connecting, connected, error }

class ServerSyncService extends ChangeNotifier {
  ServerSyncService({
    MonthFileService? monthFileService,
    WebSocketChannel Function(Uri uri)? channelFactory,
  }) : _monthFileService = monthFileService ?? MonthFileService(),
       _channelFactory = channelFactory ?? WebSocketChannel.connect;

  final MonthFileService _monthFileService;
  final WebSocketChannel Function(Uri uri) _channelFactory;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Completer? _initialSyncCompleter;

  SyncConnectionState _connectionState = SyncConnectionState.disconnected;
  String? _lastError;
  bool _isApplyingRemoteChange = false;
  final Map<String, DateTime> _tombstones = {};

  EntryArchiveStore? _store;

  SyncConnectionState get connectionState => _connectionState;
  bool get isConnected => _connectionState == SyncConnectionState.connected;
  String? get lastError => _lastError;
  bool get isApplyingRemoteChange => _isApplyingRemoteChange;

  void attachStore(EntryArchiveStore store) {
    _store = store;
  }

  String buildEntryKey({required DailyEntry entry}) {
    return entry.uid;
  }

  Future<void> connectAndInitialSync({
    required String serverUrl,
    required InitialSyncMode mode,
  }) async {
    final store = _store;
    if (store == null) {
      throw StateError('Call attachStore(store) before connecting.');
    }

    await disconnect();

    _connectionState = SyncConnectionState.connecting;
    _lastError = null;
    notifyListeners();

    try {
      final uri = _normalizeWebSocketUri(serverUrl);
      final channel = _channelFactory(uri);
      _channel = channel;

      final completer = Completer();
      _initialSyncCompleter = completer;

      _subscription = channel.stream.listen(
        (rawMessage) {
          if (rawMessage is String) {
            _handleIncomingMessage(rawMessage);
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          _lastError = 'WebSocket error: $error';
          _connectionState = SyncConnectionState.error;
          if (!completer.isCompleted) {
            completer.completeError(error, stackTrace);
          }
          notifyListeners();
        },
        onDone: () {
          if (!completer.isCompleted) {
            completer.completeError(
              StateError('WebSocket closed before initial sync completed.'),
            );
          }
          _connectionState = SyncConnectionState.disconnected;
          notifyListeners();
        },
        cancelOnError: false,
      );

      final request = {
        'type': 'initial_sync',
        'payload': {
          'mode': mode.name,
          'archive': _serializeArchive(store.archive),
          'tombstones': _tombstones.map(
            (key, value) => MapEntry(key, value.toIso8601String()),
          ),
        },
      };
      channel.sink.add(jsonEncode(request));

      final responsePayload = await completer.future.timeout(
        const Duration(seconds: 15),
      );

      await _applyArchivePayload(responsePayload);

      _connectionState = SyncConnectionState.connected;
      notifyListeners();
    } catch (e) {
      _lastError = 'Initial sync failed: $e';
      _connectionState = SyncConnectionState.error;
      notifyListeners();
      rethrow;
    } finally {
      _initialSyncCompleter = null;
    }
  }

  void notifyEntryUpserted({
    required String year,
    required String month,
    required String dayLabel,
    required DailyEntry entry,
  }) {
    if (_isApplyingRemoteChange || !isConnected || _channel == null) {
      return;
    }

    entry.lastModified = DateTime.now().toUtc();

    final key = buildEntryKey(entry: entry);
    _tombstones.remove(key);

    final envelope = {
      'type': 'entry_upsert',
      'payload': {
        'year': year,
        'month': month,
        'dayLabel': dayLabel,
        'entry': _entryToJson(entry),
      },
    };
    _channel!.sink.add(jsonEncode(envelope));
  }

  void notifyEntryDeleted({
    required String year,
    required String month,
    required String dayLabel,
    required DailyEntry entry,
  }) {
    if (_isApplyingRemoteChange || !isConnected || _channel == null) return;

    final deletedAt = DateTime.now().toUtc();
    final key = buildEntryKey(entry: entry);
    _tombstones[key] = deletedAt;

    final envelope = {
      'type': 'entry_delete',
      'payload': {
        'year': year,
        'month': month,
        'dayLabel': dayLabel,
        'entryKey': key,
        'deletedAt': deletedAt.toIso8601String(),
      },
    };
    _channel!.sink.add(jsonEncode(envelope));
  }

  Future<void> _handleIncomingMessage(String rawMessage) async {
    final decoded = jsonDecode(rawMessage) as Map<String, dynamic>;
    final type = decoded['type'] as String?;
    final payload = (decoded['payload'] as Map<String, dynamic>?) ?? const {};

    if (type == 'initial_sync_complete') {
      final completer = _initialSyncCompleter;
      if (completer != null && !completer.isCompleted) {
        completer.complete(payload);
      }
      return;
    }

    final store = _store;
    if (store == null) return;

    _isApplyingRemoteChange = true;
    try {
      switch (type) {
        case 'archive_state':
          await _applyArchivePayload(payload);
          break;

        case 'entry_upsert':
          final year = payload['year'] as String;
          final month = payload['month'] as String;
          final dayLabel = payload['dayLabel'] as String;
          final incomingEntry = _entryFromJson(
            payload['entry'] as Map<String, dynamic>,
          );
          await _upsertEntryInStore(
            store: store,
            year: year,
            month: month,
            dayLabel: dayLabel,
            incoming: incomingEntry,
          );
          break;

        case 'entry_delete':
          final year = payload['year'] as String;
          final month = payload['month'] as String;
          final dayLabel = payload['dayLabel'] as String;
          final entryKey = payload['entryKey'] as String;
          final deletedAt =
              DateTime.tryParse(payload['deletedAt'] as String? ?? '') ??
              DateTime.now().toUtc();
          _tombstones[entryKey] = deletedAt;
          await _deleteEntryInStore(
            store: store,
            year: year,
            month: month,
            dayLabel: dayLabel,
            targetKey: entryKey,
          );
          break;
      }
    } finally {
      _isApplyingRemoteChange = false;
    }
  }

  Future<void> _applyArchivePayload(Map<String, dynamic> payload) async {
    final store = _store;
    if (store == null) return;

    final rawTombstones =
        (payload['tombstones'] as Map<String, dynamic>?) ?? const {};
    _tombstones.clear();
    for (final item in rawTombstones.entries) {
      final parsed = DateTime.tryParse(item.value.toString());
      if (parsed != null) {
        _tombstones[item.key] = parsed;
      }
    }

    final archiveJson =
        (payload['archive'] as Map<String, dynamic>?) ?? const {};
    final nextArchive = _deserializeArchive(archiveJson);

    final rootDir = await getApplicationDocumentsDirectory();
    await _syncLocalFilesWithArchive(rootDir: rootDir, archive: nextArchive);

    store.replaceArchive(nextArchive);
  }

  Future<void> _syncLocalFilesWithArchive({
    required Directory rootDir,
    required EntryArchive archive,
  }) async {
    if (!await rootDir.exists()) {
      await rootDir.create(recursive: true);
    }

    // Remove stale year directories or month .org files absent from the new archive
    final yearPattern = RegExp(r'^\d{4}$');
    final existingEntities = await rootDir.list(followLinks: false).toList();
    for (final entity in existingEntities) {
      if (entity is Directory) {
        final yearName = p.basename(entity.path);
        if (!yearPattern.hasMatch(yearName)) continue;

        final validMonths = archive[yearName]?.keys.toSet() ?? const <String>{};
        if (validMonths.isEmpty) {
          await entity.delete(recursive: true);
          continue;
        }

        final files = await entity.list(followLinks: false).toList();
        for (final file in files) {
          if (file is File && p.extension(file.path).toLowerCase() == '.org') {
            final monthName = p.basenameWithoutExtension(file.path);
            if (!validMonths.contains(monthName)) {
              await file.delete();
            }
          }
        }
      }
    }

    // Write all current archive months to disk
    for (final yearEntry in archive.entries) {
      for (final monthEntry in yearEntry.value.entries) {
        await _writeMonthOrgFile(
          rootDir: rootDir,
          year: yearEntry.key,
          month: monthEntry.key,
          days: monthEntry.value,
        );
      }
    }
  }

  Future<void> _upsertEntryInStore({
    required EntryArchiveStore store,
    required String year,
    required String month,
    required String dayLabel,
    required DailyEntry incoming,
  }) async {
    final monthsMap = store.archive.putIfAbsent(year, () => {});
    final daysList = monthsMap.putIfAbsent(month, () => []);

    var day = daysList.cast<Day?>().firstWhere(
      (d) => d?.label == dayLabel,
      orElse: () => null,
    );
    if (day == null) {
      day = Day(dayLabel);
      daysList.add(day);
    }

    final incomingKey = buildEntryKey(entry: incoming);

    final existingIndex = day.entries.indexWhere(
      (e) => buildEntryKey(entry: e) == incomingKey,
    );

    if (existingIndex >= 0) {
      final existing = day.entries[existingIndex];
      final existingMod =
          existing.lastModified ?? DateTime.fromMillisecondsSinceEpoch(0);
      final incomingMod =
          incoming.lastModified ?? DateTime.fromMillisecondsSinceEpoch(0);

      if (!incomingMod.isBefore(existingMod)) {
        day.entries[existingIndex] = incoming;
      }
    } else {
      day.addEntry(incoming);
    }

    await _writeMonthOrgFile(
      rootDir: await getApplicationDocumentsDirectory(),
      year: year,
      month: month,
      days: daysList,
    );
    store.notifyListeners();
  }

  Future<void> _deleteEntryInStore({
    required EntryArchiveStore store,
    required String year,
    required String month,
    required String dayLabel,
    required String targetKey,
  }) async {
    final daysList = store.archive[year]?[month];
    if (daysList == null) return;

    var removedAny = false;
    for (final day in daysList) {
      if (day.label != dayLabel) continue;
      final before = day.entries.length;
      day.entries.removeWhere((e) => buildEntryKey(entry: e) == targetKey);
      if (day.entries.length != before) {
        removedAny = true;
      }
    }

    if (removedAny) {
      await _writeMonthOrgFile(
        rootDir: await getApplicationDocumentsDirectory(),
        year: year,
        month: month,
        days: daysList,
      );
      store.notifyListeners();
    }
  }

  Future<void> _writeMonthOrgFile({
    required Directory rootDir,
    required String year,
    required String month,
    required List<Day> days,
  }) async {
    final yearDir = Directory(p.join(rootDir.path, year));
    final serialized = Parser.serialize(year, month, days);
    await _monthFileService.writeMonthFileContent(
      yearDir: yearDir,
      monthName: month,
      content: serialized,
    );
  }

  Uri _normalizeWebSocketUri(String rawUrl) {
    final trimmed = rawUrl.trim();
    final parsed = Uri.parse(trimmed);
    if (parsed.scheme == 'http') {
      return parsed.replace(scheme: 'ws');
    }
    if (parsed.scheme == 'https') {
      return parsed.replace(scheme: 'wss');
    }
    return parsed;
  }

  Map<String, dynamic> _serializeArchive(EntryArchive archive) {
    final result = <String, dynamic>{};
    for (final yearEntry in archive.entries) {
      final monthsJson = <String, dynamic>{};
      for (final monthEntry in yearEntry.value.entries) {
        monthsJson[monthEntry.key] = monthEntry.value
            .map(
              (day) => {
                'label': day.label,
                'entries': day.entries.map(_entryToJson).toList(),
              },
            )
            .toList();
      }
      result[yearEntry.key] = monthsJson;
    }
    return result;
  }

  EntryArchive _deserializeArchive(Map<String, dynamic> json) {
    final result = <String, Map<String, List<Day>>>{};
    for (final yearEntry in json.entries) {
      final monthsMap = <String, List<Day>>{};
      final rawMonths = (yearEntry.value as Map<String, dynamic>?) ?? const {};
      for (final monthEntry in rawMonths.entries) {
        final rawDays = (monthEntry.value as List<dynamic>?) ?? const [];
        monthsMap[monthEntry.key] = rawDays.map((rawDay) {
          final map = rawDay as Map<String, dynamic>;
          final day = Day(map['label'] as String);
          final rawEntries = (map['entries'] as List<dynamic>?) ?? const [];
          for (final item in rawEntries) {
            day.addEntry(_entryFromJson(item as Map<String, dynamic>));
          }
          return day;
        }).toList();
      }
      result[yearEntry.key] = monthsMap;
    }
    return result;
  }

  Map<String, dynamic> _entryToJson(DailyEntry entry) => {
    'type': entry.type.name,
    'title': entry.title,
    'state': entry.state?.name,
    'content': entry.content,
    'date': entry.date?.toIso8601String(),
    'calendarId': entry.calendarId,
    'lastModified': entry.lastModified?.toIso8601String(),
    'uid': entry.uid,
  };

  DailyEntry _entryFromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'note';
    final type = EntryType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => EntryType.note,
    );

    final stateName = json['state'] as String?;
    final state = stateName == null
        ? null
        : TodoState.values.firstWhere(
            (s) => s.name == stateName,
            orElse: () => TodoState.todo,
          );

    final dateStr = json['date'] as String?;
    final modStr = json['lastModified'] as String?;

    return DailyEntry(
      type: type,
      title: json['title'] as String? ?? '',
      state: state,
      content: json['content'] as String?,
      date: dateStr != null ? DateTime.tryParse(dateStr) : null,
      calendarId: json['calendarId'] as String?,
      lastModified: modStr != null ? DateTime.tryParse(modStr) : null,
      uid: json['uid'] as String?,
    );
  }

  Future<void> disconnect() async {
    await _subscription?.cancel();
    _subscription = null;
    await _channel?.sink.close();
    _channel = null;
    if (_connectionState != SyncConnectionState.disconnected) {
      _connectionState = SyncConnectionState.disconnected;
      notifyListeners();
    }
  }

  Future<bool> canReachServer(
    String serverUrl, {
    Duration timeout = const Duration(seconds: 3),
  }) async {
    final uri = _normalizeWebSocketUri(serverUrl);
    WebSocketChannel? probeChannel;
    try {
      probeChannel = _channelFactory(uri);
      await probeChannel.ready.timeout(timeout);
      return true;
    } catch (e) {
      debugPrint('[SYNC][canReachServer] server unreachable ($uri): $e');
      return false;
    } finally {
      await probeChannel?.sink.close();
    }
  }

  @override
  void dispose() {
    unawaited(disconnect());
    super.dispose();
  }
}
