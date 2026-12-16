import 'package:bullet_org/controllers/settings_page_controller.dart';
import 'package:bullet_org/services/settings_service.dart';
import 'package:material_ui/material_ui.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    this.settingsService,
  });

  final SettingsService? settingsService;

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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Settings'),
            centerTitle: true,
          ),
          body: _controller.isLoading
              ? const Center(child: CircularProgressIndicator())
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        'Synchronization',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _urlController,
                        validator: _controller.validateUrl,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: 'Sync Server URL',
                          hintText: 'http://192.168.1.50:8080',
                          border: const OutlineInputBorder(),
                          suffixIcon: _controller.hasUrl
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  tooltip: 'Clear URL',
                                  onPressed:
                                      _controller.isSaving ? null : _handleClear,
                                )
                              : null,
                        ),
                        onChanged: _controller.updateSyncServerUrl,
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: _controller.isSaving ? null : _handleSave,
                        icon: const Icon(Icons.save),
                        label: Text(
                          _controller.isSaving ? 'Saving...' : 'Save Settings',
                        ),
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}