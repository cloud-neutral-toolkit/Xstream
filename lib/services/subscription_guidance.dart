import 'dart:io';

import 'package:url_launcher/url_launcher.dart';

/// Encapsulates compliant guidance to the workspace subscription portal.
class SubscriptionGuidance {
  SubscriptionGuidance._();

  static final Uri panelUri =
      Uri.https('xconnect.svc.plus', '/panel/subscription');

  static const String panelUrl = 'https://xconnect.svc.plus/panel/subscription';

  static const bool _appleIapEnabled =
      bool.fromEnvironment('XCONNECT_APPLE_IAP_ENABLED');

  /// App Store builds (iOS/iPadOS, or macOS when StoreKit IAP is enabled)
  /// must not render clickable external links that steer users to web
  /// subscription or checkout pages.
  static bool get allowsExternalPanelLink =>
      !Platform.isIOS && !_appleIapEnabled;

  static Future<bool> openPanel() async {
    if (!allowsExternalPanelLink) return false;
    try {
      return await launchUrl(panelUri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
