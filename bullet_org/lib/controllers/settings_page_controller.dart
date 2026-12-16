import 'package:bullet_org/services/settings_service.dart';
import 'package:material_ui/material_ui.dart';

class SettingsPageController extends ChangeNotifier {
  SettingsPageController({
    SettingsService? settingsService,
  }) : _settingsService = settingsService ?? SettingsService();

  final SettingsService _settingsService;

  String _syncServerUrl = '';
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  String get syncServerUrl => _syncServerUrl;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  bool get hasUrl => _syncServerUrl.isNotEmpty;

  Future<void> loadSettings() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final savedUrl = await _settingsService.getSyncServerUrl();
      _syncServerUrl = savedUrl ?? '';
    } catch (e) {
      _errorMessage = 'Failed to load settings: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void updateSyncServerUrl(String value) {
    if (_syncServerUrl == value) return;
    _syncServerUrl = value;
    notifyListeners();
  }

  String? validateUrl(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null; // Allow empty to clear/disable sync server
    }

    final uri = Uri.tryParse(trimmed);
    final isHttp = uri?.scheme == 'http' || uri?.scheme == 'https';
    if (uri == null || !isHttp || uri.host.isEmpty) {
      return 'Enter a valid http:// or https:// URL';
    }

    return null;
  }

  Future<bool> saveSettings() async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final raw = _syncServerUrl.trim();
      await _settingsService.setSyncServerUrl(raw.isEmpty ? null : raw);
      final normalized = await _settingsService.getSyncServerUrl();
      _syncServerUrl = normalized ?? '';
      return true;
    } catch (e) {
      _errorMessage = 'Failed to save settings: $e';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> clearUrl() async {
    _syncServerUrl = '';
    return saveSettings();
  }
}