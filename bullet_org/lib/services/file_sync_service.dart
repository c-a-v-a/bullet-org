// lib/services/file_sync_service.dart

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class FileSyncService {
  FileSyncService({
    required this.baseUrl,
    http.Client? client,
    this.requestTimeout = const Duration(seconds: 6),
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;
  final Duration requestTimeout;

  Uri? _tryBuildUri(String path, {Map<String, String>? queryParameters}) {
    final trimmed = baseUrl.trim();
    if (trimmed.isEmpty) return null;

    final cleanBase = trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;

    final uri = Uri.tryParse('$cleanBase$path');
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return null;
    }

    if (uri.scheme != 'http' && uri.scheme != 'https') {
      return null;
    }

    return queryParameters == null || queryParameters.isEmpty
        ? uri
        : uri.replace(queryParameters: queryParameters);
  }

  Uri? _monthUri(String year, String month, {bool force = false}) {
    final query = <String, String>{
      'year': year,
      'month': month,
      if (force) 'force': 'true',
    };
    return _tryBuildUri('/sync/month', queryParameters: query);
  }

  Uri? _manifestUri() {
    return _tryBuildUri('/sync/manifest');
  }

  Future<File> _localMonthFile(String year, String month) async {
    final rootDir = await getApplicationDocumentsDirectory();
    return File(p.join(rootDir.path, year, '$month.org'));
  }

  Future<void> pushMonth({required String year, required String month, bool force = false}) async {
    final uri = _monthUri(year, month, force: force);
    if (uri == null) return;

    try {
      final file = await _localMonthFile(year, month);
      if (!await file.exists()) return;

      final stat = await file.stat();
      final content = await file.readAsString();

      final response = await _client
          .put(
            uri,
            headers: {
              'content-type': 'text/plain; charset=utf-8',
              'x-last-modified': stat.modified.toUtc().toIso8601String(),
            },
            body: content,
          )
          .timeout(requestTimeout);

      if (response.statusCode == 409) {
        debugPrint('FileSyncService: conflict on $month $year (409).');
        return;
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          'FileSyncService: push failed for $month $year '
          '(${response.statusCode}): ${response.body}',
        );
      }
    } catch (e) {
      debugPrint('FileSyncService: pushMonth skipped due to error: $e');
    }
  }

  Future<bool> pullMonth({required String year, required String month}) async {
    final uri = _monthUri(year, month);
    if (uri == null) return false;

    try {
      final response = await _client.get(uri).timeout(requestTimeout);
      if (response.statusCode == 404) {
        return false;
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          'FileSyncService: pull failed for $month $year '
          '(${response.statusCode}): ${response.body}',
        );
        return false;
      }

      final file = await _localMonthFile(year, month);
      await file.parent.create(recursive: true);
      await file.writeAsString(response.body, flush: true);

      final serverModifiedHeader = response.headers['x-last-modified'];
      final serverModified = serverModifiedHeader != null
          ? DateTime.tryParse(serverModifiedHeader)
          : null;

      if (serverModified != null) {
        try {
          await file.setLastModified(serverModified);
        } catch (e) {
          debugPrint('FileSyncService: could not set lastModified: $e');
        }
      }

      return true;
    } catch (e) {
      debugPrint('FileSyncService: pullMonth skipped due to error: $e');
      return false;
    }
  }

  Future<bool> syncAll() async {
    final uri = _manifestUri();
    if (uri == null) return false;

    try {
      final response = await _client.get(uri).timeout(requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          'FileSyncService: manifest fetch failed '
          '(${response.statusCode}): ${response.body}',
        );
        return false;
      }

      final decodedBody = jsonDecode(response.body);
      if (decodedBody is! Map<String, dynamic>) {
        debugPrint('FileSyncService: unexpected manifest format.');
        return false;
      }

      final remoteFiles = (decodedBody['files'] as List<dynamic>? ?? const []);

      var anyLocalChanged = false;
      final seenKeys = <String>{};

      for (final item in remoteFiles) {
        if (item is! Map<String, dynamic>) continue;

        final year = item['year']?.toString();
        final month = item['month']?.toString();
        final modifiedRaw = item['modifiedAt']?.toString();
        if (year == null || month == null || modifiedRaw == null) continue;

        final remoteModified = DateTime.tryParse(modifiedRaw)?.toUtc();
        if (remoteModified == null) continue;

        seenKeys.add('$year/$month');

        final localFile = await _localMonthFile(year, month);
        if (!await localFile.exists()) {
          final pulled = await pullMonth(year: year, month: month);
          
          if (pulled) anyLocalChanged = true;
          continue;
        }

        final localModified = (await localFile.stat()).modified.toUtc();
        if (remoteModified.isAfter(localModified)) {
          final pulled = await pullMonth(year: year, month: month);

          if (pulled) anyLocalChanged = true;
        } else if (localModified.isAfter(remoteModified)) {
          await pushMonth(year: year, month: month);
        }
      }

      // Push local-only month files that aren't on the server yet
      final rootDir = await getApplicationDocumentsDirectory();
      if (await rootDir.exists()) {
        await for (final entity in rootDir.list(recursive: true, followLinks: false)) {
          if (entity is File && p.extension(entity.path).toLowerCase() == '.org') {
            final rel = p.relative(entity.path, from: rootDir.path);
            final parts = p.split(rel);

            if (parts.length == 2 && RegExp(r'^\d{4}$').hasMatch(parts[0])) {
              final year = parts[0];
              final month = p.basenameWithoutExtension(parts[1]);

              if (!seenKeys.contains('$year/$month')) {
                await pushMonth(year: year, month: month);
              }
            }
          }
        }
      }

      return anyLocalChanged;
    } catch (e) {
      debugPrint('FileSyncService: syncAll skipped due to error: $e');
      return false;
    }
  }
}