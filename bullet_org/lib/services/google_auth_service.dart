import 'dart:convert';
import 'dart:io';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/calendar/v3.dart' as cal;
import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

class GoogleAuthService {
  GoogleAuthService({
    this.scopes = const [cal.CalendarApi.calendarScope],
    String? serverClientId,
    String? desktopClientId,
    String? desktopClientSecret,
    http.Client? baseHttpClient,
  }) : _serverClientId =
           serverClientId ??
           const String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID'),
       _desktopClientId =
           desktopClientId ??
           const String.fromEnvironment('GOOGLE_DESKTOP_CLIENT_ID'),
       _desktopClientSecret =
           desktopClientSecret ??
           const String.fromEnvironment('GOOGLE_DESKTOP_CLIENT_SECRET'),
       _baseHttpClient = baseHttpClient ?? http.Client();

  final List<String> scopes;
  final String _serverClientId;
  final String _desktopClientId;
  final String _desktopClientSecret;
  final http.Client _baseHttpClient;

  bool _androidInitialized = false;

  Future<File> _linuxCredentialsFile() async {
    final dir = await getApplicationSupportDirectory();

    return File(p.join(dir.path, 'google_calendar_credentials.json'));
  }

  Future<http.Client?> restoreClient() async {
    if (Platform.isAndroid) {
      return _restoreAndroidClient();
    }

    if (Platform.isLinux) {
      return _restoreLinuxClient();
    }

    throw UnsupportedError('Unsupported platform: ${Platform.operatingSystem}');
  }

  Future<http.Client?> signIn() async {
    if (Platform.isAndroid) {
      return _signInAndroid();
    }
    if (Platform.isLinux) {
      return _signInLinux();
    }
    throw UnsupportedError('Unsupported platform: ${Platform.operatingSystem}');
  }

  // ======
  // ANDROID
  // ======
  Future<void> _ensureAndroidInitialized() async {
    if (_androidInitialized) return;

    final trimmedServerClientId = _serverClientId.trim();

    await GoogleSignIn.instance.initialize(
      serverClientId: trimmedServerClientId.isEmpty
          ? null
          : trimmedServerClientId,
    );

    _androidInitialized = true;
  }

  Future<http.Client?> _restoreAndroidClient() async {
    await _ensureAndroidInitialized();

    final GoogleSignInAccount? account = await GoogleSignIn.instance
        .attemptLightweightAuthentication();
    if (account == null) return null;

    final GoogleSignInClientAuthorization? auth = await account
        .authorizationClient
        .authorizationForScopes(scopes);
    if (auth == null) return null;

    return auth.authClient(scopes: scopes);
  }

  Future<http.Client?> _signInAndroid() async {
    await _ensureAndroidInitialized();

    final GoogleSignInAccount account = await GoogleSignIn.instance
        .authenticate(scopeHint: scopes);

    final GoogleSignInClientAuthorization auth =
        await account.authorizationClient.authorizationForScopes(scopes) ??
        await account.authorizationClient.authorizeScopes(scopes);

    return auth.authClient(scopes: scopes);
  }

  ClientId _buildDesktopClientId() {
    final clientId = _desktopClientId.trim();
    if (clientId.isEmpty) {
      throw StateError(
        'Missing GOOGLE_DESKTOP_CLIENT_ID. Pass it via '
        '--dart-define=GOOGLE_DESKTOP_CLIENT_ID=... when running on Linux.',
      );
    }

    final secret = _desktopClientSecret.trim();
    if (secret.isEmpty) {
      throw StateError(
        'Missing GOOGLE_DESKTOP_CLIENT_SECRET. Pass it via '
        '--dart-define=GOOGLE_DESKTOP_CLIENT_SECRET=... when running on Linux.',
      );
    }

    return ClientId(clientId, secret);
  }

  // ======
  // LINUX
  // ======
  Future<void> _saveLinuxCredentials(AccessCredentials credentials) async {
    final file = await _linuxCredentialsFile();

    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(credentials.toJson()), flush: true);
  }

  Future<AccessCredentials?> _loadLinuxCredentials() async {
    final file = await _linuxCredentialsFile();
    if (!await file.exists()) return null;

    final raw = await file.readAsString();
    final decoded = jsonDecode(raw);

    if (decoded is! Map<String, dynamic>) return null;

    return AccessCredentials.fromJson(decoded);
  }

  Future<http.Client?> _restoreLinuxClient() async {
    final saved = await _loadLinuxCredentials();
    if (saved == null) return null;

    final clientId = _buildDesktopClientId();
    AccessCredentials active = saved;

    if (saved.accessToken.hasExpired) {
      if (saved.refreshToken == null) {
        return null;
      }
      try {
        active = await refreshCredentials(clientId, saved, _baseHttpClient);

        await _saveLinuxCredentials(active);
      } catch (_) {
        return null;
      }
    }

    final client = autoRefreshingClient(clientId, active, _baseHttpClient);

    client.credentialUpdates.listen((updated) {
      _saveLinuxCredentials(updated);
    });

    return client;
  }

  Future<http.Client?> _signInLinux() async {
    final clientId = _buildDesktopClientId();

    final credentials = await obtainAccessCredentialsViaUserConsent(
      clientId,
      scopes,
      _baseHttpClient,
      (url) async {
        final uri = Uri.parse(url);
        if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          throw StateError('Could not open browser for Google login: $url');
        }
      },
    );

    await _saveLinuxCredentials(credentials);

    final client = autoRefreshingClient(clientId, credentials, _baseHttpClient);
    client.credentialUpdates.listen((updated) {
      _saveLinuxCredentials(updated);
    });
    return client;
  }

  void dispose() {
    _baseHttpClient.close();
  }
}
