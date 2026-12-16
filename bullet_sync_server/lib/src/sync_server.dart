import 'dart:async';

import 'package:bullet_sync_server/src/archive_storage.dart';
import 'package:bullet_sync_server/src/sync_engine.dart';
import 'package:bullet_sync_server/src/sync_protocol.dart';
import 'package:org_parser/org_parser.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class BulletSyncServer {
  BulletSyncServer({required this.storage, SyncEngine? engine})
    : _engine = engine ?? SyncEngine();

  final ArchiveStorage storage;
  final SyncEngine _engine;

  final Set<WebSocketChannel> _clients = {};
  final Map<String, DateTime> _tombstones = {};
  EntryArchive _archive = {};
  Future<void> _opQueue = Future.value();

  Future<void> init() async {
    _archive = await storage.loadArchive();
  }

  Future<void> start({Object address = '0.0.0.0', int port = 8080}) async {
    await init();

    final handler = webSocketHandler((WebSocketChannel channel, _) {
      _clients.add(channel);

      channel.stream.listen(
        (message) {
          if (message is String) {
            _enqueue(() => _handleMessage(channel, message));
          }
        },
        onDone: () => _clients.remove(channel),
        onError: (_, _) => _clients.remove(channel),
      );
    });

    await shelf_io.serve(handler, address, port);
  }

  Future<void> _enqueue(Future<void> Function() action) {
    _opQueue = _opQueue.then((_) => action());
    return _opQueue;
  }

  Future<void> _handleMessage(WebSocketChannel sender, String raw) async {
    final envelope = SyncEnvelope.fromJsonString(raw);

    switch (envelope.type) {
      case 'initial_sync':
        final modeStr = envelope.payload['mode'] as String? ?? 'pull';
        final mode = modeStr == 'push'
            ? InitialSyncMode.push
            : InitialSyncMode.pull;
        final clientArchiveJson =
            (envelope.payload['archive'] as Map<String, dynamic>?) ?? const {};
        final clientArchive = deserializeArchive(clientArchiveJson);

        final rawTombstones =
            (envelope.payload['tombstones'] as Map<String, dynamic>?) ??
            const {};
        for (final entry in rawTombstones.entries) {
          final parsed = DateTime.tryParse(entry.value.toString());
          if (parsed != null) {
            final existing = _tombstones[entry.key];
            if (existing == null || parsed.isAfter(existing)) {
              _tombstones[entry.key] = parsed;
            }
          }
        }

        final result = _engine.mergeArchives(
          targetArchive: _archive,
          sourceArchive: clientArchive,
          tombstones: _tombstones,
          preferSourceOnTie: mode == InitialSyncMode.push,
        );

        _archive = result.mergedArchive;
        _tombstones
          ..clear()
          ..addAll(result.tombstones);

        await storage.saveArchive(_archive);

        final response = SyncEnvelope(
          type: 'initial_sync_complete',
          payload: {
            'mode': mode.name,
            'archive': serializeArchive(_archive),
            'tombstones': _tombstones.map(
              (k, v) => MapEntry(k, v.toIso8601String()),
            ),
          },
        );
        sender.sink.add(response.toJsonString());

        // Broadcast updated state to other connected instances
        _broadcast(
          SyncEnvelope(
            type: 'archive_state',
            payload: {
              'archive': serializeArchive(_archive),
              'tombstones': _tombstones.map(
                (k, v) => MapEntry(k, v.toIso8601String()),
              ),
            },
          ),
          exclude: sender,
        );
        break;

      case 'entry_upsert':
        final year = envelope.payload['year'] as String;
        final month = envelope.payload['month'] as String;
        final dayLabel = envelope.payload['dayLabel'] as String;
        final entry = entryFromJson(
          envelope.payload['entry'] as Map<String, dynamic>,
        );
        entry.lastModified ??= DateTime.now().toUtc();

        final incomingSingle = <String, Map<String, List<Day>>>{
          year: {
            month: [
              (() {
                final d = Day(dayLabel);
                d.addEntry(entry);
                return d;
              })(),
            ],
          },
        };

        final merged = _engine.mergeArchives(
          targetArchive: _archive,
          sourceArchive: incomingSingle,
          tombstones: _tombstones,
          preferSourceOnTie: true,
        );

        _archive = merged.mergedArchive;
        _tombstones
          ..clear()
          ..addAll(merged.tombstones);

        await storage.saveArchive(_archive);
        _broadcast(envelope, exclude: sender);
        break;

      case 'entry_delete':
        final year = envelope.payload['year'] as String;
        final month = envelope.payload['month'] as String;
        final dayLabel = envelope.payload['dayLabel'] as String;
        final entryKey = envelope.payload['entryKey'] as String;
        final deletedAt =
            DateTime.tryParse(envelope.payload['deletedAt'] as String? ?? '') ??
            DateTime.now().toUtc();

        final currentTombstone = _tombstones[entryKey];
        if (currentTombstone == null || deletedAt.isAfter(currentTombstone)) {
          _tombstones[entryKey] = deletedAt;
          _removeEntryByKey(
            year: year,
            month: month,
            dayLabel: dayLabel,
            targetKey: entryKey,
          );
          await storage.saveArchive(_archive);
          _broadcast(envelope, exclude: sender);
        }
        break;
    }
  }

  void _removeEntryByKey({
    required String year,
    required String month,
    required String dayLabel,
    required String targetKey,
  }) {
    final days = _archive[year]?[month];
    if (days == null) return;

    for (final day in days) {
      if (day.label != dayLabel) continue;
      day.entries.removeWhere((e) {
        final key = _engine.entryKey(entry: e);
        return key == targetKey;
      });
    }
  }

  void _broadcast(SyncEnvelope envelope, {WebSocketChannel? exclude}) {
    final encoded = envelope.toJsonString();
    for (final client in List<WebSocketChannel>.from(_clients)) {
      if (client == exclude) continue;
      client.sink.add(encoded);
    }
  }
}
