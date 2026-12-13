import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';

const _acknowledgmentKey = 'vpnPrivacyDisclosure.v2';

Future<bool> confirmVpnPrivacyDisclosure(BuildContext context) async {
  final preferences = await SharedPreferences.getInstance();
  if (!context.mounted) return false;
  if (preferences.getBool(_acknowledgmentKey) == true) return true;

  final acknowledged = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(context.l10n.get('vpnPrivacyDisclosureTitle')),
      scrollable: true,
      content: Text(context.l10n.get('vpnPrivacyDisclosureBody')),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(context.l10n.get('cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(context.l10n.get('vpnPrivacyDisclosureContinue')),
        ),
      ],
    ),
  );
  if (acknowledged != true) return false;
  await preferences.setBool(_acknowledgmentKey, true);
  return true;
}
