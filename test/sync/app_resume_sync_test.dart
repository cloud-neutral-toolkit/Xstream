import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xconnect/services/notifications/quota_notifications.dart';
import 'package:xconnect/services/session/session_manager.dart';
import 'package:xconnect/services/sqlite_node_store.dart';
import 'package:xconnect/services/sync/desktop_sync_service.dart';
import 'package:xconnect/services/sync/sync_state.dart';
import 'package:xconnect/utils/app_log_file.dart';
import 'package:xconnect/utils/global_config.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = SessionManager.instance;
  final sync = DesktopSyncService.instance;
  late Directory support;

  setUpAll(() async {
    support = await Directory.systemTemp.createTemp('app-resume-sync');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => support.path,
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'session.baseUrl': 'https://accounts.example',
      'session.token': 'session-token',
      'session.username': 'user@example',
    });
    session.onSessionReset = null;
    await session.init();
    await DnsConfig.init();
    await XhttpAdvancedConfig.init();
    await QuotaNotifications.instance.selectAccount(null);
    await SyncStateStore.instance.init();
    await SyncStateStore.instance.recordSuccess(
      nodeCount: 1,
      nodeIds: 'node-a',
    );
    sync.resetResumeSyncThrottleForTesting();
    sync.clockForTesting = DateTime.now;
    GlobalState.activeNodeName.value = '';
  });

  tearDownAll(() async {
    sync.dispose();
    await AppLogFile.flush();
    SqliteNodeStore.resetForTesting();
    await support.delete(recursive: true);
  });

  test(
    'syncOnAppResume respects 60s healthy cooldown and 5s degraded cooldown',
    () async {
      var accessCalls = 0;
      var now = DateTime.utc(2026, 12, 16, 10, 0, 0);
      sync.clockForTesting = () => now;
      sync.client = MockClient((request) async {
        if (request.url.path.endsWith('/network-access')) {
          accessCalls++;
          return http.Response(
            jsonEncode({
              'accountId': 'account-a',
              'mode': 'personal',
              'allowed': true,
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/usage/summary')) {
          return http.Response(
            jsonEncode({
              'accountUuid': 'account-a',
              'totalBytes': 1024,
              'usedBytes': 1024,
              'includedQuotaBytes': 32212254720,
              'remainingIncludedQuota': 32212253696,
              'networkAccessState': 'active',
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/nodes')) {
          return http.Response(
            jsonEncode([
              {
                'id': 'node-a',
                'name': 'Node A',
                'vless_uri':
                    'vless://11111111-1111-4111-8111-111111111111@node-a.example.com:443?type=xhttp#NodeA',
              },
            ]),
            200,
          );
        }
        return http.Response('', 404);
      });

      // Healthy state: first resume syncs, +30s is skipped, +61s syncs.
      expect(await sync.syncOnAppResume(), isTrue);
      expect(accessCalls, 1);

      now = now.add(const Duration(seconds: 30));
      expect(await sync.syncOnAppResume(), isFalse);
      expect(accessCalls, 1);

      now = now.add(const Duration(seconds: 31));
      expect(await sync.syncOnAppResume(), isTrue);
      expect(accessCalls, 2);

      // Degraded state (quota/sync error): +6s triggers prompt recovery sync.
      await SyncStateStore.instance.recordError('quotaPaused');
      now = now.add(const Duration(seconds: 3));
      expect(await sync.syncOnAppResume(), isFalse);
      expect(accessCalls, 2);

      now = now.add(const Duration(seconds: 3));
      expect(await sync.syncOnAppResume(), isTrue);
      expect(accessCalls, 3);
    },
  );

  test('syncOnAppResume is a no-op when logged out', () async {
    await session.logout();
    expect(await sync.syncOnAppResume(), isFalse);
  });
}
