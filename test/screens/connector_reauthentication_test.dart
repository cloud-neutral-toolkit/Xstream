import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xconnect/l10n/app_localizations.dart';
import 'package:xconnect/screens/login_screen.dart';
import 'package:xconnect/services/session/session_manager.dart';
import 'package:xconnect/services/sync/desktop_sync_service.dart';
import 'package:xconnect/services/sync/sync_state.dart';

void main() {
  testWidgets('rejected persisted session offers login without signing out',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'session.baseUrl': 'https://accounts.example',
      'session.username': 'member@example',
      'session.token': 'rejected-session',
      'sync.lastError': 'connectorAuthenticationRequired',
    });
    final session = SessionManager.instance;
    session.onSessionReset = null;
    await session.init();
    final store = SyncStateStore.instance;
    await store.init();
    await tester.pumpWidget(const MaterialApp(
      localizationsDelegates: [AppLocalizations.delegate],
      locale: Locale('en'),
      home: Scaffold(body: LoginScreen()),
    ));
    await tester.pumpAndSettle();
    final reauthenticate = find.text('Sign in again');
    expect(reauthenticate, findsNothing);
    await tester.runAsync(() async {
      await store.recordError(DesktopSyncService.syncUnavailableMessage);
    });
    await tester.pumpAndSettle();
    expect(reauthenticate, findsNothing);

    store.recordTransientError('subscriptionExpired');
    await tester.pumpAndSettle();
    expect(find.text('Your subscription has expired. Please renew.'),
        findsOneWidget);
    expect(find.text('Renew subscription'), findsOneWidget);
    expect(reauthenticate, findsNothing);

    store.recordTransientError(DesktopSyncService.sessionExpiredMessage);
    await tester.pumpAndSettle();
    expect(find.text('Renew subscription'), findsNothing);
    expect(reauthenticate, findsOneWidget);
    await tester.ensureVisible(reauthenticate);
    await tester.tap(reauthenticate);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'https://accounts.example'),
        findsOneWidget);
    expect(find.widgetWithText(TextField, 'member@example'), findsOneWidget);
    expect(session.sessionToken, 'rejected-session');
    expect(session.isLoggedIn, isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
