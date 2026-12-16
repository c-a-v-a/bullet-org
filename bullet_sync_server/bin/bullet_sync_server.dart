import 'dart:io';

import 'package:bullet_sync_server/bullet_sync_server.dart';

Future<void> main(List<String> args) async {
  final dataPath = args.isNotEmpty
      ? args.first
      : (Platform.environment['BULLET_ORG_DATA_DIR'] ?? './sync_data');
  final port = int.tryParse(Platform.environment['PORT'] ?? '8080') ?? 8080;

  final server = BulletSyncServer(
    storage: ArchiveStorage(rootDirectory: Directory(dataPath)),
  );

  stdout.writeln(
    'Starting Bullet Sync Server on ws://0.0.0.0:$port using "$dataPath"...',
  );
  await server.start(port: port);
}
