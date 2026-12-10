import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';

class OrgSyncServer {
  OrgSyncServer(this.storageDir);

  final Directory storageDir;
  static final RegExp _yearPattern = RegExp(r'^\d{4}$');
  static final RegExp _monthPattern = RegExp(r'^[A-Za-z]+$');

  Handler get handler {
    final router = Router();

    router.get('/health', (Request request) {
      return Response.ok(
        jsonEncode({'status': 'ok'}),
        headers: {'content-type': 'application/json'},
      );
    });

    router.get('/sync/manifest', _handleManifest);
    router.get('/sync/month', _handleDownloadMonth);
    router.put('/sync/month', _handleUploadMonth);
    router.delete('/sync/month', _handleDeleteMonth);

    return const Pipeline()
        .addMiddleware(logRequests())
        .addHandler(router.call);
  }

  File? _resolveMonthFile(String? year, String? month) {
    if (year == null || month == null) return null;
    if (!_yearPattern.hasMatch(year) || !_monthPattern.hasMatch(month)) {
      return null;
    }

    final cleanMonth = _capitalize(month);
    final resolved = p.normalize(
      p.join(storageDir.path, year, '$cleanMonth.org'),
    );
    final rootNormalized = p.normalize(storageDir.path);

    // Guard against path traversal
    if (!p.isWithin(rootNormalized, resolved)) {
      return null;
    }

    return File(resolved);
  }

  String _capitalize(String value) {
    if (value.isEmpty) return value;
    return '${value[0].toUpperCase()}${value.substring(1).toLowerCase()}';
  }

  Future<Response> _handleManifest(Request request) async {
    if (!await storageDir.exists()) {
      await storageDir.create(recursive: true);
    }

    final files = [];

    await for (final entity in storageDir.list(recursive: true, followLinks: false)) {
      if (entity is File && p.extension(entity.path).toLowerCase() == '.org') {
        final relative = p.relative(entity.path, from: storageDir.path);
        final parts = p.split(relative);
        if (parts.length == 2 && _yearPattern.hasMatch(parts[0])) {
          final stat = await entity.stat();
          files.add({
            'year': parts[0],
            'month': p.basenameWithoutExtension(parts[1]),
            'modifiedAt': stat.modified.toUtc().toIso8601String(),
            'size': stat.size,
          });
        }
      }
    }

    return Response.ok(
      jsonEncode({'files': files}),
      headers: {'content-type': 'application/json'},
    );
  }

  Future<Response> _handleDownloadMonth(Request request) async {
    final year = request.url.queryParameters['year'];
    final month = request.url.queryParameters['month'];
    final file = _resolveMonthFile(year, month);

    if (file == null) {
      return Response(400, body: 'Invalid year or month parameter');
    }

    if (!await file.exists()) {
      return Response.notFound('Month file not found');
    }

    final stat = await file.stat();
    final content = await file.readAsString();

    return Response.ok(
      content,
      headers: {
        'content-type': 'text/plain; charset=utf-8',
        'x-last-modified': stat.modified.toUtc().toIso8601String(),
      },
    );
  }

  Future<Response> _handleUploadMonth(Request request) async {
    final year = request.url.queryParameters['year'];
    final month = request.url.queryParameters['month'];
    final force = request.url.queryParameters['force'] == 'true';
    final file = _resolveMonthFile(year, month);

    if (file == null) {
      return Response(400, body: 'Invalid year or month parameter');
    }

    final incomingHeader = request.headers['x-last-modified'];
    final incomingModified = incomingHeader != null
        ? DateTime.tryParse(incomingHeader)?.toUtc()
        : DateTime.now().toUtc();

    if (incomingModified == null) {
      return Response(400, body: 'Invalid X-Last-Modified header');
    }

    if (!force && await file.exists()) {
      final currentStat = await file.stat();
      final serverModified = currentStat.modified.toUtc();

      if (serverModified.isAfter(incomingModified)) {
        return Response(
          409,
          body: jsonEncode({
            'error': 'conflict',
            'serverModifiedAt': serverModified.toIso8601String(),
            'clientModifiedAt': incomingModified.toIso8601String(),
          }),
          headers: {'content-type': 'application/json'},
        );
      }
    }

    final body = await request.readAsString();
    await file.parent.create(recursive: true);
    await file.writeAsString(body, flush: true);
    await file.setLastModified(incomingModified);

    final updatedStat = await file.stat();

    return Response.ok(
      jsonEncode({
        'status': 'synced',
        'year': year,
        'month': _capitalize(month!),
        'modifiedAt': updatedStat.modified.toUtc().toIso8601String(),
      }),
      headers: {'content-type': 'application/json'},
    );
  }

  Future<Response> _handleDeleteMonth(Request request) async {
    final year = request.url.queryParameters['year'];
    final month = request.url.queryParameters['month'];
    final file = _resolveMonthFile(year, month);

    if (file == null) {
      return Response(400, body: 'Invalid year or month parameter');
    }

    if (await file.exists()) {
      await file.delete();
    }

    return Response.ok(
      jsonEncode({'status': 'deleted'}),
      headers: {'content-type': 'application/json'},
    );
  }
}

Future<void> main(List<String> args) async {
  final port = int.tryParse(Platform.environment['PORT'] ?? '8080') ?? 8080;
  final dataPath = Platform.environment['ORG_DATA_DIR'] ?? './org_data';
  final host = InternetAddress.anyIPv4;

  final syncServer = OrgSyncServer(Directory(dataPath));
  final server = await shelf_io.serve(syncServer.handler, host, port);

  print('Org sync server running at http://${server.address.host}:${server.port}');
  print('Storing .org files in ${Directory(dataPath).absolute.path}');
}