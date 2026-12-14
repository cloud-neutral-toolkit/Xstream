import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'permission_guide_service.dart';
import 'sync/desktop_sync_service.dart';

/// Persists first-run onboarding visibility so returning users and users who
/// dismiss the guide do not see the empty-state onboarding card repeatedly.
class HomeOnboardingPreferences {
  HomeOnboardingPreferences._();

  static final HomeOnboardingPreferences instance =
      HomeOnboardingPreferences._();

  static const _guideEnabledKey = 'onboarding.guideEnabled';
  static const _completedFirstConnectionKey =
      'onboarding.completedFirstConnection';

  final ValueNotifier<bool> guideEnabled = ValueNotifier<bool>(true);
  final ValueNotifier<bool> completedFirstConnection =
      ValueNotifier<bool>(false);

  bool get isActive => guideEnabled.value && !completedFirstConnection.value;

  Future<void> init({bool hasExistingSetup = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final storedEnabled = prefs.getBool(_guideEnabledKey);
    final storedCompleted = prefs.getBool(_completedFirstConnectionKey);
    final completed = storedCompleted ?? hasExistingSetup;

    guideEnabled.value = storedEnabled ?? true;
    completedFirstConnection.value = completed;

    if (storedCompleted == null && hasExistingSetup) {
      await prefs.setBool(_completedFirstConnectionKey, true);
    }
  }

  Future<void> dismissGuide() async {
    guideEnabled.value = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_guideEnabledKey, false);
  }

  Future<void> setGuideEnabled(bool enabled) async {
    guideEnabled.value = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_guideEnabledKey, enabled);
    if (enabled) {
      completedFirstConnection.value = false;
      await prefs.setBool(_completedFirstConnectionKey, false);
    }
  }

  Future<void> markFirstConnectionCompleted() async {
    if (completedFirstConnection.value) return;
    completedFirstConnection.value = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_completedFirstConnectionKey, true);
  }

  @visibleForTesting
  void resetForTesting({
    bool guideEnabled = true,
    bool completedFirstConnection = false,
  }) {
    this.guideEnabled.value = guideEnabled;
    this.completedFirstConnection.value = completedFirstConnection;
  }
}

enum HomeGuidanceStage {
  emptyUnauthenticated,
  syncingInitialNodes,
  syncError,
  emptyAuthenticated,
  needsTunnelPermission,
  readyToConnect,
  connected,
}

enum HomeLatencyQuality {
  none,
  good,
  fair,
  high,
}

HomeLatencyQuality classifyHomeLatency(int? latencyMs) {
  if (latencyMs == null || latencyMs < 0) return HomeLatencyQuality.none;
  if (latencyMs < 300) return HomeLatencyQuality.good;
  if (latencyMs <= 500) return HomeLatencyQuality.fair;
  return HomeLatencyQuality.high;
}

class HomeGuidanceState {
  const HomeGuidanceState({
    required this.stage,
    required this.showEmptyOnboarding,
    required this.hideConnectionFab,
    required this.completedSteps,
    required this.stepAccountOrConfigDone,
    required this.stepPermissionDone,
    required this.stepConnectedDone,
    required this.isSessionExpired,
    required this.isQuotaPaused,
    this.isSubscriptionExpired = false,
    this.isAccountUnavailable = false,
    required this.isPermissionDenied,
    required this.showFirstPermissionTip,
    required this.showPermissionDeniedBanner,
    this.showAccountUnavailableBanner = false,
    required this.showSyncErrorBanner,
    required this.showDataPlaneFailureBanner,
    required this.showHighLatencyHint,
    required this.latencyQuality,
  });

  final HomeGuidanceStage stage;
  final bool showEmptyOnboarding;
  final bool hideConnectionFab;
  final int completedSteps;
  final bool stepAccountOrConfigDone;
  final bool stepPermissionDone;
  final bool stepConnectedDone;
  final bool isSessionExpired;
  final bool isQuotaPaused;
  final bool isSubscriptionExpired;
  final bool isAccountUnavailable;
  final bool isPermissionDenied;
  final bool showFirstPermissionTip;
  final bool showPermissionDeniedBanner;
  final bool showAccountUnavailableBanner;
  final bool showSyncErrorBanner;
  final bool showDataPlaneFailureBanner;
  final bool showHighLatencyHint;
  final HomeLatencyQuality latencyQuality;
}

HomeGuidanceState resolveHomeGuidanceState({
  required bool hasNodes,
  required bool isLoggedIn,
  required bool isSyncing,
  required String? syncLastError,
  required String? quotaNotice,
  required bool requiresPacketTunnelStatus,
  required String packetTunnelStatus,
  required String? packetTunnelLastError,
  required bool hasActiveConnection,
  required bool hasActiveTunnel,
  required bool onboardingActive,
  required int? activeLatencyMs,
  required bool hasDataPlaneFailure,
}) {
  final hasSyncError = syncLastError != null && syncLastError.trim().isNotEmpty;
  final isSessionExpired =
      syncLastError == DesktopSyncService.sessionExpiredMessage;
  final isQuotaPaused = quotaNotice == 'quotaPaused';
  final isSubscriptionExpired = syncLastError == 'subscriptionExpired';
  final isAccountUnavailable = isSubscriptionExpired ||
      isQuotaPaused ||
      quotaNotice == 'quotaEmpty' ||
      syncLastError == 'quotaPaused' ||
      syncLastError == 'traffic_stopped';
  final isPermissionDenied =
      PermissionGuideService.looksLikePacketTunnelPermissionDenied(
    packetTunnelLastError,
  );
  final tunnelNotConfigured =
      requiresPacketTunnelStatus && packetTunnelStatus == 'not_configured';

  final stepAccountOrConfigDone = hasNodes;
  final stepPermissionDone = !requiresPacketTunnelStatus ||
      (!tunnelNotConfigured &&
          !isPermissionDenied &&
          (hasNodes || packetTunnelStatus != 'unknown'));
  final stepConnectedDone = hasActiveConnection;
  final completedSteps = (stepAccountOrConfigDone ? 1 : 0) +
      (stepPermissionDone ? 1 : 0) +
      (stepConnectedDone ? 1 : 0);

  final latencyQuality = hasActiveConnection
      ? classifyHomeLatency(activeLatencyMs)
      : HomeLatencyQuality.none;

  final HomeGuidanceStage stage;
  if (hasActiveConnection) {
    stage = HomeGuidanceStage.connected;
  } else if (!hasNodes && !hasActiveTunnel) {
    if (!isLoggedIn) {
      stage = HomeGuidanceStage.emptyUnauthenticated;
    } else if (isSyncing) {
      stage = HomeGuidanceStage.syncingInitialNodes;
    } else if (hasSyncError) {
      stage = HomeGuidanceStage.syncError;
    } else {
      stage = HomeGuidanceStage.emptyAuthenticated;
    }
  } else if (requiresPacketTunnelStatus &&
      (tunnelNotConfigured || isPermissionDenied)) {
    stage = HomeGuidanceStage.needsTunnelPermission;
  } else {
    stage = HomeGuidanceStage.readyToConnect;
  }

  final showEmptyOnboarding = !hasNodes && !hasActiveTunnel && onboardingActive;
  final hideConnectionFab = showEmptyOnboarding;
  final showFirstPermissionTip =
      stage == HomeGuidanceStage.needsTunnelPermission &&
          !isPermissionDenied &&
          onboardingActive;
  final showPermissionDeniedBanner =
      !hasActiveConnection && hasNodes && isPermissionDenied;
  final showAccountUnavailableBanner = isLoggedIn &&
      isAccountUnavailable &&
      (!showEmptyOnboarding || isSubscriptionExpired);
  final showSyncErrorBanner = isLoggedIn &&
      hasSyncError &&
      (!showEmptyOnboarding ||
          syncLastError == DesktopSyncService.syncUnavailableMessage);
  final showDataPlaneFailureBanner = hasActiveConnection && hasDataPlaneFailure;
  final showHighLatencyHint = hasActiveConnection &&
      !hasDataPlaneFailure &&
      latencyQuality == HomeLatencyQuality.high;

  return HomeGuidanceState(
    stage: stage,
    showEmptyOnboarding: showEmptyOnboarding,
    hideConnectionFab: hideConnectionFab,
    completedSteps: completedSteps,
    stepAccountOrConfigDone: stepAccountOrConfigDone,
    stepPermissionDone: stepPermissionDone,
    stepConnectedDone: stepConnectedDone,
    isSessionExpired: isSessionExpired,
    isQuotaPaused: isQuotaPaused,
    isSubscriptionExpired: isSubscriptionExpired,
    isAccountUnavailable: isAccountUnavailable,
    isPermissionDenied: isPermissionDenied,
    showFirstPermissionTip: showFirstPermissionTip,
    showPermissionDeniedBanner: showPermissionDeniedBanner,
    showAccountUnavailableBanner: showAccountUnavailableBanner,
    showSyncErrorBanner: showSyncErrorBanner,
    showDataPlaneFailureBanner: showDataPlaneFailureBanner,
    showHighLatencyHint: showHighLatencyHint,
    latencyQuality: latencyQuality,
  );
}
