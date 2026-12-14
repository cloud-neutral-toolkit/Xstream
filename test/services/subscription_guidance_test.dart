import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xconnect/services/subscription_guidance.dart';

void main() {
  test('SubscriptionGuidance exposes canonical panel URI', () {
    expect(
      SubscriptionGuidance.panelUri.toString(),
      'https://xconnect.svc.plus/panel/subscription',
    );
    expect(
      SubscriptionGuidance.panelUrl,
      'https://xconnect.svc.plus/panel/subscription',
    );
  });

  test('SubscriptionGuidance disables external link on iOS', () {
    if (Platform.isIOS) {
      expect(SubscriptionGuidance.allowsExternalPanelLink, isFalse);
    } else {
      expect(
        SubscriptionGuidance.allowsExternalPanelLink,
        !const bool.fromEnvironment('XCONNECT_APPLE_IAP_ENABLED'),
      );
    }
  });
}
