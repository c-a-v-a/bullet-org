import 'package:bullet_org/controllers/settings_page_controller.dart';
import 'package:bullet_org/services/server_sync_service.dart';
import 'package:bullet_org/services/settings_service.dart';
import 'package:material_ui/material_ui.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    this.settingsService,
    this.syncService,
  });

  final SettingsService? settingsService;
  final ServerSyncService? syncService;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final SettingsPageController _controller;
  final TextEditingController _urlController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _controller = SettingsPageController(
      settingsService: widget.settingsService,
      syncService: widget.syncService,
    );
    _initSettings();
  }

  @override
  void dispose() {
    _controller.dispose();
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _initSettings() async {
    await _controller.loadSettings();
    if (!mounted) return;
    _urlController.text = _controller.syncServerUrl;
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    final saved = await _controller.saveSettings();
    if (!mounted) return;

    _urlController.text = _controller.syncServerUrl;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved
              ? 'Sync server URL saved'
              : (_controller.errorMessage ?? 'Failed to save settings'),
        ),
      ),
    );
  }

  Future<void> _handleClear() async {
    _urlController.clear();
    final cleared = await _controller.clearUrl();
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          cleared
              ? 'Sync server URL cleared'
              : (_controller.errorMessage ?? 'Failed to clear settings'),
        ),
      ),
    );
  }

  Future<void> _handleSync(InitialSyncMode mode) async {
    if (!_formKey.currentState!.validate()) return;

    final ok = await _controller.syncNow(mode);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (mode == InitialSyncMode.pull
                  ? 'Pulled latest entries from server'
                  : 'Pushed local entries to server')
              : (_controller.errorMessage ?? 'Sync failed'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: const Text('Settings'), centerTitle: true),
          body: _controller.isLoading
              ? const Center(child: CircularProgressIndicator())
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        'Synchronization',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      _buildConnectionStatusCard(context),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _urlController,
                        validator: _controller.validateUrl,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: 'Sync Server URL (ws://)',
                          hintText: 'ws://192.168.1.50:8080',
                          border: const OutlineInputBorder(),
                          suffixIcon: _controller.hasUrl
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  tooltip: 'Clear URL',
                                  onPressed: _controller.isSaving
                                      ? null
                                      : _handleClear,
                                )
                              : null,
                        ),
                        onChanged: _controller.updateSyncServerUrl,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _controller.isSaving ? null : _handleSave,
                        icon: const Icon(Icons.save),
                        label: Text(
                          _controller.isSaving ? 'Saving...' : 'Save Settings',
                        ),
                      ),
                      if (widget.syncService != null) ...[
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _controller.canSync
                                    ? () => _handleSync(InitialSyncMode.pull)
                                    : null,
                                icon: const Icon(Icons.cloud_download_outlined),
                                label: const Text('Pull'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _controller.canSync
                                    ? () => _handleSync(InitialSyncMode.push)
                                    : null,
                                icon: const Icon(Icons.cloud_upload_outlined),
                                label: const Text('Push'),
                              ),
                            ),
                          ],
                        ),
                        if (_controller.connectionState ==
                            SyncConnectionState.connected) ...[
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _controller.disconnectSync,
                            icon: const Icon(Icons.link_off),
                            label: const Text('Disconnect'),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
        );
      },
    );
  }

  Widget _buildConnectionStatusCard(BuildContext context) {
    final state = _controller.connectionState;
    final (IconData icon, Color color, String label) = switch (state) {
      SyncConnectionState.connected => (
          Icons.cloud_done,
          Colors.green,
          'Connected',
        ),
      SyncConnectionState.connecting => (
          Icons.sync,
          Colors.amber,
          'Connecting...',
        ),
      SyncConnectionState.error => (
          Icons.error_outline,
          Theme.of(context).colorScheme.error,
          'Connection Error',
        ),
      SyncConnectionState.disconnected => (
          Icons.cloud_off,
          Colors.grey,
          'Disconnected',
        ),
    };

    return Card(
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text('WebSocket Status: $label'),
        subtitle: _controller.syncLastError != null
            ? Text(_controller.syncLastError!)
            : null,
      ),
    );
  }
}