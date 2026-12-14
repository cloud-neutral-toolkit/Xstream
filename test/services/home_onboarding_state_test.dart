import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xconnect/services/home_onboarding_state.dart';
import 'package:xconnect/services/sync/desktop_sync_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('classifyHomeLatency', () {
    test('classifies null, negative, good, fair, and high thresholds', () {
      expect(classifyHomeLatency(null), HomeLatencyQuality.none);
      expect(classifyHomeLatency(-1), HomeLatencyQuality.none);
      expect(classifyHomeLatency(0), HomeLatencyQuality.good);
      expect(classifyHomeLatency(299), HomeLatencyQuality.good);
      expect(classifyHomeLatency(300), HomeLatencyQuality.fair);
      expect(classifyHomeLatency(500), HomeLatencyQuality.fair);
      expect(classifyHomeLatency(501), HomeLatencyQuality.high);
    });
  });

  group('resolveHomeGuidanceState', () {
    HomeGuidanceState resolve({
      bool hasNodes = false,
      bool isLoggedIn = false,
      bool isSyncing = false,
      String? syncLastError,
      String? quotaNotice,
      bool requiresPacketTunnelStatus = true,
      String packetTunnelStatus = 'unknown',
      String? packetTunnelLastError,
      bool hasActiveConnection = false,
      bool hasActiveTunnel = false,
      bool onboardingActive = true,
      int? activeLatencyMs,
      bool hasDataPlaneFailure = false,
    }) {
      return resolveHomeGuidanceState(
        hasNodes: hasNodes,
        isLoggedIn: isLoggedIn,
        isSyncing: isSyncing,
        syncLastError: syncLastError,
        quotaNotice: quotaNotice,
        requiresPacketTunnelStatus: requiresPacketTunnelStatus,
        packetTunnelStatus: packetTunnelStatus,
        packetTunnelLastError: packetTunnelLastError,
        hasActiveConnection: hasActiveConnection,
        hasActiveTunnel: hasActiveTunnel,
        onboardingActive: onboardingActive,
        activeLatencyMs: activeLatencyMs,
        hasDataPlaneFailure: hasDataPlaneFailure,
      );
    }

    test('empty unauthenticated new user sees 0/3 onboarding and hides FAB',
        () {
      final state = resolve();
      expect(state.stage, HomeGuidanceStage.emptyUnauthenticated);
      expect(state.showEmptyOnboarding, isTrue);
      expect(state.hideConnectionFab, isTrue);
      expect(state.completedSteps, 0);
      expect(state.stepAccountOrConfigDone, isFalse);
      expect(state.stepPermissionDone, isFalse);
      expect(state.stepConnectedDone, isFalse);
    });

    test('syncing initial nodes stage shows onboarding syncing state', () {
      final state = resolve(isLoggedIn: true, isSyncing: true);
      expect(state.stage, HomeGuidanceStage.syncingInitialNodes);
      expect(state.showEmptyOnboarding, isTrue);
      expect(state.hideConnectionFab, isTrue);
    });

    test('sync error stage distinguishes session expiry', () {
      final regularError = resolve(
        isLoggedIn: true,
        syncLastError: 'syncUnavailable',
      );
      expect(regularError.stage, HomeGuidanceStage.syncError);
      expect(regularError.isSessionExpired, isFalse);
      expect(regularError.showEmptyOnboarding, isTrue);

      final expired = resolve(
        isLoggedIn: true,
        syncLastError: DesktopSyncService.sessionExpiredMessage,
      );
      expect(expired.stage, HomeGuidanceStage.syncError);
      expect(expired.isSessionExpired, isTrue);
    });

    test('empty authenticated stage detects paused quota', () {
      final normal = resolve(isLoggedIn: true);
      expect(normal.stage, HomeGuidanceStage.emptyAuthenticated);
      expect(normal.isQuotaPaused, isFalse);

      final paused = resolve(isLoggedIn: true, quotaNotice: 'quotaPaused');
      expect(paused.stage, HomeGuidanceStage.emptyAuthenticated);
      expect(paused.isQuotaPaused, isTrue);
    });

    test('nodes present with unconfigured tunnel enters needsTunnelPermission',
        () {
      final state = resolve(
        hasNodes: true,
        packetTunnelStatus: 'not_configured',
      );
      expect(state.stage, HomeGuidanceStage.needsTunnelPermission);
      expect(state.showEmptyOnboarding, isFalse);
      expect(state.hideConnectionFab, isFalse);
      expect(state.completedSteps, 1);
      expect(state.showFirstPermissionTip, isTrue);
      expect(state.showPermissionDeniedBanner, isFalse);
    });

    test('permission denied shows permission banner instead of first tip', () {
      final state = resolve(
        hasNodes: true,
        packetTunnelStatus: 'disconnected',
        packetTunnelLastError: 'vpn_permission_denied',
      );
      expect(state.stage, HomeGuidanceStage.needsTunnelPermission);
      expect(state.isPermissionDenied, isTrue);
      expect(state.showFirstPermissionTip, isFalse);
      expect(state.showPermissionDeniedBanner, isTrue);
    });

    test('nodes ready to connect enters readyToConnect with 2/3 steps done',
        () {
      final state = resolve(
        hasNodes: true,
        packetTunnelStatus: 'disconnected',
      );
      expect(state.stage, HomeGuidanceStage.readyToConnect);
      expect(state.completedSteps, 2);
      expect(state.showEmptyOnboarding, isFalse);
      expect(state.hideConnectionFab, isFalse);
    });

    test('connected stage exposes data plane failure or high latency hint', () {
      final healthy = resolve(
        hasNodes: true,
        hasActiveConnection: true,
        hasActiveTunnel: true,
        packetTunnelStatus: 'connected',
        activeLatencyMs: 120,
      );
      expect(healthy.stage, HomeGuidanceStage.connected);
      expect(healthy.completedSteps, 3);
      expect(healthy.latencyQuality, HomeLatencyQuality.good);
      expect(healthy.showHighLatencyHint, isFalse);
      expect(healthy.showDataPlaneFailureBanner, isFalse);

      final highLatency = resolve(
        hasNodes: true,
        hasActiveConnection: true,
        hasActiveTunnel: true,
        packetTunnelStatus: 'connected',
        activeLatencyMs: 650,
      );
      expect(highLatency.latencyQuality, HomeLatencyQuality.high);
      expect(highLatency.showHighLatencyHint, isTrue);

      final dataPlaneBroken = resolve(
        hasNodes: true,
        hasActiveConnection: true,
        hasActiveTunnel: true,
        packetTunnelStatus: 'connected',
        activeLatencyMs: 650,
        hasDataPlaneFailure: true,
      );
      expect(dataPlaneBroken.showDataPlaneFailureBanner, isTrue);
      expect(dataPlaneBroken.showHighLatencyHint, isFalse);
    });

    test('active tunnel with no saved nodes never hides connection controls',
        () {
      final state = resolve(
        hasNodes: false,
        hasActiveTunnel: true,
        packetTunnelStatus: 'connecting',
      );
      expect(state.showEmptyOnboarding, isFalse);
      expect(state.hideConnectionFab, isFalse);
    });

    test(
        'onboardingActive false suppresses onboarding and first tip but keeps runtime errors',
        () {
      final emptyDismissed = resolve(onboardingActive: false);
      expect(emptyDismissed.showEmptyOnboarding, isFalse);
      expect(emptyDismissed.hideConnectionFab, isFalse);

      final firstTipDismissed = resolve(
        hasNodes: true,
        packetTunnelStatus: 'not_configured',
        onboardingActive: false,
      );
      expect(firstTipDismissed.showFirstPermissionTip, isFalse);

      final runtimeErrors = resolve(
        hasNodes: true,
        isLoggedIn: true,
        syncLastError: 'syncUnavailable',
        packetTunnelStatus: 'disconnected',
        packetTunnelLastError: 'vpn_permission_denied',
        onboardingActive: false,
      );
      expect(runtimeErrors.showSyncErrorBanner, isTrue);
      expect(runtimeErrors.showPermissionDeniedBanner, isTrue);
    });

    test('renewal remains visible when sync withdraws the last managed node',
        () {
      final state =
          resolve(isLoggedIn: true, syncLastError: 'subscriptionExpired');
      expect(state.showEmptyOnboarding, isTrue);
      expect(state.showAccountUnavailableBanner, isTrue);
      expect(
          resolve(
                  isLoggedIn: true,
                  syncLastError: DesktopSyncService.sessionExpiredMessage)
              .showAccountUnavailableBanner,
          isFalse);
      expect(resolve(isLoggedIn: true).showAccountUnavailableBanner, isFalse);
    });

    test('detects subscription expiry and quota exhaustion unavailability', () {
      final expired = resolve(
        hasNodes: true,
        isLoggedIn: true,
        syncLastError: 'subscriptionExpired',
      );
      expect(expired.isSubscriptionExpired, isTrue);
      expect(expired.isAccountUnavailable, isTrue);
      expect(expired.showAccountUnavailableBanner, isTrue);

      final quotaEmpty = resolve(
        hasNodes: true,
        isLoggedIn: true,
        quotaNotice: 'quotaEmpty',
      );
      expect(quotaEmpty.isSubscriptionExpired, isFalse);
      expect(quotaEmpty.isAccountUnavailable, isTrue);
      expect(quotaEmpty.showAccountUnavailableBanner, isTrue);

      final quotaPaused = resolve(
        hasNodes: true,
        isLoggedIn: true,
        quotaNotice: 'quotaPaused',
      );
      expect(quotaPaused.isQuotaPaused, isTrue);
      expect(quotaPaused.isAccountUnavailable, isTrue);
      expect(quotaPaused.showAccountUnavailableBanner, isTrue);
    });
  });

  group('HomeOnboardingPreferences', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      HomeOnboardingPreferences.instance.resetForTesting();
    });

    test('new install starts with onboarding active', () async {
      await HomeOnboardingPreferences.instance.init(hasExistingSetup: false);
      expect(HomeOnboardingPreferences.instance.guideEnabled.value, isTrue);
      expect(
        HomeOnboardingPreferences.instance.completedFirstConnection.value,
        isFalse,
      );
      expect(HomeOnboardingPreferences.instance.isActive, isTrue);
    });

    test('upgraded existing user skips first-run onboarding automatically',
        () async {
      await HomeOnboardingPreferences.instance.init(hasExistingSetup: true);
      expect(
        HomeOnboardingPreferences.instance.completedFirstConnection.value,
        isTrue,
      );
      expect(HomeOnboardingPreferences.instance.isActive, isFalse);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('onboarding.completedFirstConnection'), isTrue);
    });

    test(
        'dismissGuide disables onboarding and setGuideEnabled(true) re-arms it',
        () async {
      await HomeOnboardingPreferences.instance.init(hasExistingSetup: false);
      await HomeOnboardingPreferences.instance.markFirstConnectionCompleted();
      expect(HomeOnboardingPreferences.instance.isActive, isFalse);

      await HomeOnboardingPreferences.instance.dismissGuide();
      expect(HomeOnboardingPreferences.instance.guideEnabled.value, isFalse);
      expect(HomeOnboardingPreferences.instance.isActive, isFalse);

      await HomeOnboardingPreferences.instance.setGuideEnabled(true);
      expect(HomeOnboardingPreferences.instance.guideEnabled.value, isTrue);
      expect(
        HomeOnboardingPreferences.instance.completedFirstConnection.value,
        isFalse,
      );
      expect(HomeOnboardingPreferences.instance.isActive, isTrue);
    });
  });
}
