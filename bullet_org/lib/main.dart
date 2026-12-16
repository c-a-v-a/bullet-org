import 'package:bullet_org/services/calendar_sync_service.dart';
import 'package:bullet_org/services/google_auth_service.dart';
import 'package:bullet_org/services/month_file_service.dart';
import 'package:bullet_org/stores/entry_archive_store.dart';
import 'package:bullet_org/ui/screens/agenda_page.dart';
import 'package:bullet_org/ui/screens/daily_entries_page.dart';
import 'package:bullet_org/ui/screens/settings_page.dart';
import 'package:bullet_org/ui/screens/year_selector_page.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:org_parser/org_parser.dart';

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
  late final EntryArchiveStore _store;

  final GoogleAuthService _googleAuth = GoogleAuthService();
  final MonthFileService _monthFileService = MonthFileService();
  
  http.Client? _googleAuthClient;
  
  int _currentIndex = 0;
  bool _isInitializing = true;

  @override
  void initState() {
    super.initState();
    _initSyncAndLoad();
  }

  Future<void> _initSyncAndLoad() async {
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

    _store = EntryArchiveStore(
      calendarSyncService: CalendarSyncService(authClient: _googleAuthClient),
      monthFileService: _monthFileService,
    );
    await _store.loadData();

    if (mounted) {
      setState(() => _isInitializing = false);
    }
  }

  @override
  void dispose() {
    if (!_isInitializing) {
      _store.dispose();
    }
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
      listenable: _store,
      builder: (context, _) {
        final Day? currentDay = _store.today();
        final now = DateTime.now();
        final currentYear = now.year.toString();
        final currentMonth = _monthFileService.monthNameForNumber(now.month);

        final List<Widget> tabs = [
          DailyEntriesPage(
            key: ValueKey(currentDay),
            store: _store,
            day: currentDay,
            year: currentYear,
            month: currentMonth,
          ),
          YearSelectorPage(store: _store),
          AgendaPage(
            store: _store,
            year: currentYear,
            month: currentMonth,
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