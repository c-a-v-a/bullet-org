import 'package:bullet_org/controllers/entry_archive_controller.dart';
import 'package:bullet_org/models/day.dart';
import 'package:bullet_org/services/calendar_sync_service.dart';
import 'package:bullet_org/services/file_sync_service.dart';
import 'package:bullet_org/services/google_auth_service.dart';
import 'package:bullet_org/services/month_file_service.dart';
import 'package:bullet_org/services/settings_service.dart';
import 'package:bullet_org/ui/screens/settings_page.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'ui/screens/agenda_page.dart';
import 'ui/screens/year_selector_page.dart';
import 'ui/screens/daily_entries_page.dart';

void main() {
  runApp(const BulletOrgApp());
}

class BulletOrgApp extends StatelessWidget {
  const BulletOrgApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Journal App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;
  late final EntryArchiveController _controller;
  final GoogleAuthService _googleAuth = GoogleAuthService();
  http.Client? _googleAuthClient;
  bool _isInitializing = true;

  @override
  void initState() {
    super.initState();
    _initSyncAndLoad();
  }

  Future<void> _initSyncAndLoad() async {
    final settings = SettingsService();
    final baseUrl = await settings.getSyncServerUrl() ?? '';

    http.Client? authClient;
    try {
      authClient = await _googleAuth.restoreClient();
      if (authClient == null && mounted) {
        await WidgetsBinding.instance.endOfFrame;
        if (mounted) {
          authClient = await _googleAuth.signIn();
        }
      }
    } catch (e) {
      debugPrint('Google sign-in on startup failed or was cancelled: $e');
    }

    if (!mounted) {
      authClient?.close();
      return;
    }

    _googleAuthClient = authClient;

    final syncService = FileSyncService(baseUrl: baseUrl);
    _controller = EntryArchiveController(fileSyncService: syncService, googleAuthClient: _googleAuthClient);
    _controller.loadData();

    if (mounted) {
      setState(() => _isInitializing = false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _googleAuthClient?.close();
    _googleAuth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isInitializing) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final Day? currentDay = _controller.today();
        final now = DateTime.now();
        final MonthFileService monthFileService = MonthFileService();

        final List<Widget> tabs = [
          DailyEntriesPage(
            day: currentDay,
            controller: _controller,
            year: now.year.toString(),
            month: monthFileService.monthNameForNumber(now.month),
          ),
          YearSelectorPage(controller: _controller),
          AgendaPage(
            controller: _controller,
            year: now.year.toString(),
            month: monthFileService.monthNameForNumber(now.month),
          ),
          const SettingsPage(),
        ];

        return Scaffold(
          body: IndexedStack(
            index: _currentIndex,
            children: tabs,
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (int index) {
              setState(() {
                _currentIndex = index;
              });
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.edit_note_outlined),
                selectedIcon: Icon(Icons.edit_note),
                label: 'Today',
              ),
              NavigationDestination(
                icon: Icon(Icons.folder_outlined),
                selectedIcon: Icon(Icons.folder),
                label: 'Entries',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_today_outlined),
                selectedIcon: Icon(Icons.calendar_today),
                label: 'Agenda',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings),
                label: 'Settings',
              ),
            ],
          ),
        );
      },
    );
  }
}