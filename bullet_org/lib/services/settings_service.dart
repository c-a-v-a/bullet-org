import 'package:shared_preferences/shared_preferences.dart';

class SettingsService {
  SettingsService({SharedPreferencesAsync? prefs})
    : _prefs = prefs ?? SharedPreferencesAsync();

  static const String _syncServerUrlKey = 'sync_server_url';

  final SharedPreferencesAsync _prefs;

  Future<String?> getSyncServerUrl() async {
    final value = await _prefs.getString(_syncServerUrlKey);
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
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
    await _prefs.setString(_syncServerUrlKey, _normalizeUrl(trimmed));
  }

  String _normalizeUrl(String raw) {
    return raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
  }
}
