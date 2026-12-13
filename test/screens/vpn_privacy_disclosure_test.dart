import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xconnect/l10n/app_localizations.dart';
import 'package:xconnect/widgets/vpn_privacy_disclosure.dart';

void main() {
  test('both notices cover optional accounts and Android scanner data', () {
    for (final entry in {'en': 'Optional sign-in', 'zh': '选择登录'}.entries) {
      final body =
          AppLocalizations(Locale(entry.key)).get('vpnPrivacyDisclosureBody');
      final intro = AppLocalizations(Locale(entry.key)).get('connectorIntro');
      expect(
          intro,
          contains(entry.key == 'en'
              ? 'do not share it with third parties'
              : '不向第三方提供订阅数据'));
      expect(body, contains(entry.value));
      expect(body, contains('ML Kit'));
      expect(body, isNot(matches(RegExp('three days|三天|zero-logging|零日志'))));
    }
  });

  testWidgets('declining prevents start and accepting remembers the notice',
      (tester) async {
    SharedPreferences.setMockInitialValues({'vpnPrivacyDisclosure.v1': true});
    var starts = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                if (await confirmVpnPrivacyDisclosure(context)) starts++;
              },
              child: const Text('Start test'),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final start = find.text('Start test');
    await tester.tap(start);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(starts, 0);

    await tester.tap(start);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue to connect'));
    await tester.pumpAndSettle();
    expect(starts, 1);

    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(starts, 2);
  });
}
