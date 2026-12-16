import 'package:bullet_org/services/server_sync_service.dart';
import 'package:bullet_org/services/settings_service.dart';
import 'package:material_ui/material_ui.dart';

class SettingsPageController extends ChangeNotifier {
  SettingsPageController({
    SettingsService? settingsService,
    this._syncService,
  })  : _settingsService = settingsService ?? SettingsService() {
    _syncService?.addListener(_handleSyncChanged);
  }

  final SettingsService _settingsService;
  final ServerSyncService? _syncService;

  String _syncServerUrl = '';
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isSyncing = false;
  String? _errorMessage;

  String get syncServerUrl => _syncServerUrl;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get isSyncing => _isSyncing;
  String? get errorMessage => _errorMessage;
  bool get hasUrl => _syncServerUrl.isNotEmpty;

  SyncConnectionState get connectionState =>
      _syncService?.connectionState ?? SyncConnectionState.disconnected;
  String? get syncLastError => _syncService?.lastError;
  bool get canSync =>
      _syncService != null &&
      SettingsService.isValidWsUrl(_syncServerUrl) &&
      !_isSyncing &&
      !_isSaving;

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

    if (!SettingsService.isValidWsUrl(trimmed)) {
      return 'Enter a valid ws:// URL (e.g. ws://192.168.1.50:8080)';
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

      if (_syncServerUrl.isEmpty) {
        await _syncService?.disconnect();
      }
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

  Future<bool> syncNow(InitialSyncMode mode) async {
    final service = _syncService;
    if (service == null) {
      _errorMessage = 'Sync service is unavailable.';
      notifyListeners();
      return false;
    }

    final trimmed = _syncServerUrl.trim();
    if (!SettingsService.isValidWsUrl(trimmed)) {
      _errorMessage = 'Save a valid ws:// URL before syncing.';
      notifyListeners();
      return false;
    }

    _isSyncing = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _settingsService.setSyncServerUrl(trimmed);
      await service.connectAndInitialSync(
        serverUrl: trimmed,
        mode: mode,
      );
      return true;
    } catch (e) {
      _errorMessage = 'Sync failed: $e';
      return false;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> disconnectSync() async {
    await _syncService?.disconnect();
  }

  void _handleSyncChanged() {
    notifyListeners();
  }

  @override
  void dispose() {
    _syncService?.removeListener(_handleSyncChanged);
    super.dispose();
  }
}