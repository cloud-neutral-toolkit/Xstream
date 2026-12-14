import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xconnect/l10n/app_localizations.dart';
import 'package:xconnect/screens/home_screen.dart';
import 'package:xconnect/services/home_onboarding_state.dart';
import 'package:xconnect/services/session/session_manager.dart';
import 'package:xconnect/services/sqlite_node_store.dart';
import 'package:xconnect/services/sync/desktop_sync_service.dart';
import 'package:xconnect/services/sync/sync_state.dart';
import 'package:xconnect/services/vpn_config_service.dart';
import 'package:xconnect/utils/app_theme.dart';
import 'package:xconnect/utils/global_config.dart';
import 'package:xconnect/widgets/home_guidance_card.dart';

Widget _wrapWithApp(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('en'), Locale('zh')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: AppTheme.lightTheme,
    home: Scaffold(body: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HomeEmptyOnboardingCard', () {
    testWidgets(
        'renders unauthenticated stage in English and triggers all actions',
        (tester) async {
      var connectorsTapped = 0;
      var importTapped = 0;
      var helpTapped = 0;
      var dismissTapped = 0;

      final state = resolveHomeGuidanceState(
        hasNodes: false,
        isLoggedIn: false,
        isSyncing: false,
        syncLastError: null,
        quotaNotice: null,
        requiresPacketTunnelStatus: true,
        packetTunnelStatus: 'not_configured',
        packetTunnelLastError: null,
        hasActiveConnection: false,
        hasActiveTunnel: false,
        onboardingActive: true,
        activeLatencyMs: null,
        hasDataPlaneFailure: false,
      );

      await tester.pumpWidget(
        _wrapWithApp(
          SingleChildScrollView(
            child: HomeEmptyOnboardingCard(
              state: state,
              onOpenConnectors: () => connectorsTapped++,
              onOpenImportConfig: () => importTapped++,
              onOpenHelp: () => helpTapped++,
              onDismissGuide: () => dismissTapped++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ready to set up your secure tunnel?'), findsOneWidget);
      expect(find.text('0 / 3'), findsOneWidget);

      for (final finder in [
        find.text('Connect Account / Sign In'),
        find.text('Already have a config? Import directly'),
        find.text('Setup guide & troubleshooting'),
        find.text('Hide guide'),
      ]) {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
      }
      await tester.pumpAndSettle();

      expect(connectorsTapped, 1);
      expect(importTapped, 1);
      expect(helpTapped, 1);
      expect(dismissTapped, 1);
    });

    testWidgets('renders Chinese locale and sync states accurately',
        (tester) async {
      var syncTapped = 0;
      var connectorsTapped = 0;

      final syncingState = resolveHomeGuidanceState(
        hasNodes: false,
        isLoggedIn: true,
        isSyncing: true,
        syncLastError: null,
        quotaNotice: null,
        requiresPacketTunnelStatus: false,
        packetTunnelStatus: 'disconnected',
        packetTunnelLastError: null,
        hasActiveConnection: false,
        hasActiveTunnel: false,
        onboardingActive: true,
        activeLatencyMs: null,
        hasDataPlaneFailure: false,
      );

      await tester.pumpWidget(
        _wrapWithApp(
          SingleChildScrollView(
            child: HomeEmptyOnboardingCard(
              state: syncingState,
              onOpenImportConfig: () {},
            ),
          ),
          locale: const Locale('zh'),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('正在同步工作区节点…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      final syncErrorState = resolveHomeGuidanceState(
        hasNodes: false,
        isLoggedIn: true,
        isSyncing: false,
        syncLastError: 'syncErrorGeneric',
        quotaNotice: null,
        requiresPacketTunnelStatus: false,
        packetTunnelStatus: 'disconnected',
        packetTunnelLastError: null,
        hasActiveConnection: false,
        hasActiveTunnel: false,
        onboardingActive: true,
        activeLatencyMs: null,
        hasDataPlaneFailure: false,
      );

      await tester.pumpWidget(
        _wrapWithApp(
          SingleChildScrollView(
            child: HomeEmptyOnboardingCard(
              state: syncErrorState,
              syncErrorMessage: 'Network timeout',
              onSyncNow: () => syncTapped++,
            ),
          ),
          locale: const Locale('zh'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('节点同步未完成'), findsOneWidget);
      expect(find.text('Network timeout'), findsOneWidget);
      final retryBtn = find.text('重新同步');
      await tester.ensureVisible(retryBtn);
      await tester.tap(retryBtn);
      expect(syncTapped, 1);

      final expiredState = resolveHomeGuidanceState(
        hasNodes: false,
        isLoggedIn: true,
        isSyncing: false,
        syncLastError: DesktopSyncService.sessionExpiredMessage,
        quotaNotice: null,
        requiresPacketTunnelStatus: false,
        packetTunnelStatus: 'disconnected',
        packetTunnelLastError: null,
        hasActiveConnection: false,
        hasActiveTunnel: false,
        onboardingActive: true,
        activeLatencyMs: null,
        hasDataPlaneFailure: false,
      );

      await tester.pumpWidget(
        _wrapWithApp(
          SingleChildScrollView(
            child: HomeEmptyOnboardingCard(
              state: expiredState,
              syncErrorMessage: '会话过期',
              onOpenConnectors: () => connectorsTapped++,
            ),
          ),
          locale: const Locale('zh'),
        ),
      );
      await tester.pumpAndSettle();
      final signInAgainBtn = find.text('重新登录');
      await tester.ensureVisible(signInAgainBtn);
      await tester.tap(signInAgainBtn);
      expect(connectorsTapped, 1);

      final quotaPausedState = resolveHomeGuidanceState(
        hasNodes: false,
        isLoggedIn: true,
        isSyncing: false,
        syncLastError: null,
        quotaNotice: 'quotaPaused',
        requiresPacketTunnelStatus: false,
        packetTunnelStatus: 'disconnected',
        packetTunnelLastError: null,
        hasActiveConnection: false,
        hasActiveTunnel: false,
        onboardingActive: true,
        activeLatencyMs: null,
        hasDataPlaneFailure: false,
      );

      await tester.pumpWidget(
        _wrapWithApp(
          SingleChildScrollView(
            child: HomeEmptyOnboardingCard(
              state: quotaPausedState,
              onSyncNow: () {},
              onOpenImportConfig: () {},
              onOpenConnectors: () {},
            ),
          ),
          locale: const Locale('zh'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('工作区同步已暂停'), findsOneWidget);
    });
  });

  group('HomeContextBanner', () {
    testWidgets('triggers primary action and dismiss callback', (tester) async {
      var primaryTapped = 0;
      var dismissed = 0;

      await tester.pumpWidget(
        _wrapWithApp(
          HomeContextBanner(
            tone: HomeContextBannerTone.warning,
            icon: Icons.warning_amber_rounded,
            title: 'Check connection',
            description: 'Diagnostics needed.',
            primaryActionLabel: 'Run Diagnostics',
            onPrimaryAction: () => primaryTapped++,
            onDismiss: () => dismissed++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Check connection'), findsOneWidget);
      await tester.tap(find.text('Run Diagnostics'));
      await tester.tap(find.byIcon(Icons.close_rounded));
      expect(primaryTapped, 1);
      expect(dismissed, 1);
    });
  });

  group('HomeScreen empty onboarding flow', () {
    late Directory support;

    setUpAll(() async {
      support = await Directory.systemTemp.createTemp('xconnect-home-guide-');
      GlobalApplicationConfig.localConfigPathOverride =
          '${support.path}/vpn_nodes.json';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => support.path,
      );
      SharedPreferences.setMockInitialValues({});
      await VpnConfig.importFromJson('[]');
      // Model a fresh install without a legacy JSON file. Home opens it
      // asynchronously, which can leave a pending read in a widget test.
      await File('${support.path}/vpn_nodes.json').delete();
    });

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      GlobalState.setTunnelModeEnabled(false);
      GlobalState.activeNodeName.value = '';
      GlobalState.lastImportedNodeName.value = '';
      HomeOnboardingPreferences.instance.resetForTesting();
    });

    tearDownAll(() async {
      SqliteNodeStore.resetForTesting();
      GlobalApplicationConfig.localConfigPathOverride = null;
      await support.delete(recursive: true);
    });

    testWidgets(
        'hides FAB during empty onboarding and restores dashboard on dismiss',
        (tester) async {
      await tester.pumpWidget(
        _wrapWithApp(
          HomeScreen(
            onOpenConnectors: () {},
            onOpenImportConfig: () {},
            onOpenHelp: () {},
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();

      expect(find.byType(HomeEmptyOnboardingCard), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);

      await tester.tap(find.text('Hide guide'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();

      expect(find.byType(HomeEmptyOnboardingCard), findsNothing);
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(
        find.text('No connections saved. Add one to get started.'),
        findsAtLeastNWidgets(1),
      );

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('shows and clears renewal guidance on an empty Chinese home',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'session.baseUrl': 'https://accounts.example',
        'session.token': 'fixture',
        'session.username': 'test@example.com'
      });
      await SessionManager.instance.init();
      final store = SyncStateStore.instance;
      store.recordTransientError('subscriptionExpired');
      await tester.pumpWidget(_wrapWithApp(HomeScreen(onOpenConnectors: () {}),
          locale: const Locale('zh')));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.text('订阅已到期，请续订'), findsOneWidget);
      expect(find.text('前往续订'), findsOneWidget);
      store.clearTransientError('subscriptionExpired');
      await tester.pumpAndSettle();
      expect(find.text('前往续订'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
