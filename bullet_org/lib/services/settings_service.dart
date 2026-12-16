import 'package:shared_preferences/shared_preferences.dart';

class SettingsService {
  SettingsService({SharedPreferencesAsync? prefs})
      : _prefs = prefs ?? SharedPreferencesAsync();

  static const String _syncServerUrlKey = 'sync_server_url';

  final SharedPreferencesAsync _prefs;

  static bool isValidWsUrl(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith('ws://')) return false;
    final uri = Uri.tryParse(trimmed);
    return uri != null && uri.scheme == 'ws' && uri.host.isNotEmpty;
  }

  Future<String?> getSyncServerUrl() async {
    final value = await _prefs.getString(_syncServerUrlKey);
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty || !isValidWsUrl(trimmed)) {
      return null;
    }
    return _normalizeUrl(trimmed);
  }

  Future<void> setSyncServerUrl(String? url) async {
    final trimmed = url?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      await _prefs.remove(_syncServerUrlKey);
      return;
    }
    if (!isValidWsUrl(trimmed)) {
      throw ArgumentError('Sync server URL must start with ws://');
    }
    await _prefs.setString(_syncServerUrlKey, _normalizeUrl(trimmed));
  }

  String _normalizeUrl(String raw) {
    return raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
  }
}