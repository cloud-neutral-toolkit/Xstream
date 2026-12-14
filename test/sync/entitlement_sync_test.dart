import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xconnect/services/session/network_access_policy.dart';
import 'package:xconnect/services/notifications/quota_notifications.dart';
import 'package:xconnect/services/session/session_manager.dart';
import 'package:xconnect/services/sync/desktop_sync_service.dart';
import 'package:xconnect/services/vpn_config_service.dart';
import 'package:xconnect/services/sqlite_node_store.dart';
import 'package:xconnect/utils/app_log_file.dart';
import 'package:xconnect/utils/global_config.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = SessionManager.instance;
  final sync = DesktopSyncService.instance;
  late Directory support;

  setUpAll(() async {
    support = await Directory.systemTemp.createTemp('entitlement-sync');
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
    for (final node in VpnConfig.allNodes.toList()) {
      VpnConfig.removeNode(node.name);
    }
    GlobalState.activeNodeName.value = '';
  });

  tearDownAll(() async {
    sync.dispose();
    await AppLogFile.flush();
    SqliteNodeStore.resetForTesting();
    await support.delete(recursive: true);
  });

  test('an explicit expired plan on access denial prompts renewal', () async {
    sync.client = MockClient((request) async =>
        http.Response('{"code":"subscription_expired"}', 401));
    final result = await sync.syncNow();
    expect(result.success, isFalse);
    expect(result.message, 'subscriptionExpired');
  });

  for (final kind in ['free', 'plus', 'team']) {
    test('$kind sync preserves and prioritizes custom imports', () async {
      final customFile = File('${support.path}/custom.json');
      await customFile.writeAsString('{"custom":true}');
      final custom = VpnNode(
        name: 'Edge',
        countryCode: 'CUSTOM',
        configPath: customFile.path,
        serviceName: 'custom.import',
      );
      VpnConfig.addNode(custom);
      GlobalState.activeNodeName.value = custom.name;
      var unavailable = false;
      var nodeStatus = 200;
      sync.client = MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer session-token');
        if (request.url.path.endsWith('/network-access')) {
          return http.Response(
            jsonEncode({
              'accountId': 'account-a',
              'mode': kind == 'team' ? 'dedicated' : 'personal',
              'allowed': true,
              if (kind == 'team') 'teamId': 'team-a',
            }),
            200,
          );
        }
        if (!request.url.path.endsWith('/nodes')) {
          return http.Response('', 404);
        }
        return http.Response(
          jsonEncode(
            unavailable
                ? []
                : [
                    {
                      'id': 'edge-a',
                      'name': 'Edge',
                      'region': 'r1',
                      'resource_class': kind,
                      'uri_scheme_xhttp':
                          'vless://11111111-1111-1111-1111-111111111111@edge.example:443'
                              '?security=tls&type=xhttp&path=%2Fsplit#Edge',
                    },
                  ],
          ),
          nodeStatus,
        );
      });

      expect((await sync.syncNow()).success, isTrue);
      final managed = VpnConfig.nodes.where((node) => node.isManaged).single;
      expect(managed.managedNodeId, 'edge-a');
      expect(await File(managed.configPath).readAsString(),
          contains('edge.example'));
      expect(managed.managedTeamId, kind == 'team' ? 'team-a' : '');
      expect(VpnConfig.nodes.first, same(custom));
      expect(VpnConfig.canUseNode(custom), isTrue);
      expect(GlobalState.activeNodeName.value, custom.name);
      expect(await customFile.readAsString(), '{"custom":true}');
      // Repeated sync updates only the stable managed identity.
      expect((await sync.syncNow()).success, isTrue);
      expect(VpnConfig.allNodes.length, 2);

      unavailable = true;
      expect((await sync.syncNow()).success, isFalse);
      expect(VpnConfig.nodes, hasLength(2));
      expect(VpnConfig.nodes.first, same(custom));
      expect(VpnConfig.nodes.any((node) => node.isManaged), isTrue);
      expect(await customFile.readAsString(), '{"custom":true}');
      expect(NetworkAccessPolicy.instance.authorizedNodeIds, isNotEmpty);
      // Empty or generic forbidden responses preserve the last known snapshot.
      nodeStatus = 403;
      expect((await sync.syncNow()).success, isFalse);
      expect(VpnConfig.nodes, hasLength(2));
    });
  }
  test(
      'quota alerts distinguish low allowance, exhaustion, rejection and recovery',
      () async {
    var remaining = 10;
    var rejected = false;
    var code = 'quota_exhausted';
    final store = QuotaNotifications.instance;
    await store.selectAccount(null);
    await store.setReminders(true);
    sync.client = MockClient((request) async {
      if (request.url.path.endsWith('/network-access')) {
        return http.Response(
            '{"mode":"personal","allowed":true,"accountId":"a"}', 200);
      }
      if (request.url.path.endsWith('/usage/summary')) {
        return http.Response(
            jsonEncode({
              'remainingIncludedQuota': remaining,
              'billingProfile': {'IncludedQuotaBytes': 100}
            }),
            200);
      }
      if (request.url.path.endsWith('/nodes')) {
        if (rejected) return http.Response(jsonEncode({'error': code}), 403);
        return http.Response(
            jsonEncode([
              {
                'id': 'edge-a',
                'name': 'Edge',
                'region': 'jp',
                'uri':
                    'vless://11111111-1111-1111-1111-111111111111@edge.example:443?type=xhttp&security=tls#Edge'
              }
            ]),
            200);
      }
      return http.Response('', 404);
    });
    expect((await sync.syncNow()).success, isTrue);
    expect(store.notice, isNull);
    remaining = 9;
    await sync.syncNow();
    expect(store.notice, 'quotaLow');
    await store.markRead();
    await sync.syncNow();
    expect(store.hasUnread, isFalse);
    remaining = 0;
    // Included quota zero does not block authorized PAYG connections.
    expect((await sync.syncNow()).success, isTrue);
    expect(store.notice, 'quotaEmpty');
    rejected = true;
    await sync.syncNow();
    expect(store.notice, 'quotaPaused');
    expect(VpnConfig.allNodes.where((n) => n.isManaged), hasLength(1));
    remaining = 100;
    rejected = false;
    expect((await sync.syncNow()).success, isTrue);
    expect(store.notice, isNull);
    rejected = true;
    code = 'forbidden';
    await sync.syncNow();
    expect(store.notice, isNull);
  });

  test(
      'plus sync picks up hk-xconnect-01 alongside both jp nodes after prior jp-only sync',
      () async {
    var includeHk = false;
    sync.client = MockClient((request) async {
      if (request.url.path.endsWith('/network-access')) {
        return http.Response(
          jsonEncode({
            'accountId': 'plus-account-1',
            'mode': 'personal',
            'allowed': true,
          }),
          200,
        );
      }
      if (!request.url.path.endsWith('/nodes')) {
        return http.Response('', 404);
      }
      final nodes = [
        if (includeHk)
          {
            'name': 'hk-xconnect-01.svc.plus',
            'region': 'hk',
            'pool_count': 1,
            'open_to_users': true,
            'address': 'hk-xconnect-01.svc.plus',
            'port': 443,
            'transport': 'xhttp',
            'path': '/split',
            'mode': 'auto',
            'security': 'tls',
            'resource_class': 'plus',
            'routing_pool': 'Media-Pool',
            'pricing_group': 'plus',
            'server_name': 'hk-xconnect-01.svc.plus',
            'uri_scheme_xhttp':
                'vless://aaaaaaaa-1111-4111-8111-111111111111@hk-xconnect-01.svc.plus:443'
                    '?encryption=none&type=xhttp&security=tls&host=hk-xconnect-01.svc.plus'
                    '&path=%2Fsplit&mode=auto&sni=hk-xconnect-01.svc.plus&fp=chrome'
                    '&alpn=h2%2Chttp%2F1.1%2Ch3#hk-xconnect-01.svc.plus',
          },
        {
          'name': 'jp-xconnect-01.svc.plus',
          'region': 'jp',
          'pool_count': 1,
          'open_to_users': true,
          'address': 'jp-xconnect-01.svc.plus',
          'port': 443,
          'transport': 'xhttp',
          'path': '/split',
          'mode': 'auto',
          'security': 'tls',
          'resource_class': 'free',
          'routing_pool': 'Media-Pool',
          'pricing_group': 'free',
          'server_name': 'jp-xconnect-01.svc.plus',
          'uri_scheme_xhttp':
              'vless://aaaaaaaa-1111-4111-8111-111111111111@jp-xconnect-01.svc.plus:443'
                  '?encryption=none&type=xhttp&security=tls&host=jp-xconnect-01.svc.plus'
                  '&path=%2Fsplit&mode=auto&sni=jp-xconnect-01.svc.plus&fp=chrome'
                  '&alpn=h2%2Chttp%2F1.1%2Ch3#jp-xconnect-01.svc.plus',
        },
        {
          'name': 'jp-xconnect-02.svc.plus',
          'region': 'jp',
          'pool_count': 1,
          'open_to_users': true,
          'address': 'jp-xconnect-02.svc.plus',
          'port': 443,
          'transport': 'xhttp',
          'path': '/split',
          'mode': 'auto',
          'security': 'tls',
          'resource_class': 'plus',
          'routing_pool': 'Media-Pool',
          'pricing_group': 'plus',
          'server_name': 'jp-xconnect-02.svc.plus',
          'uri_scheme_xhttp':
              'vless://aaaaaaaa-1111-4111-8111-111111111111@jp-xconnect-02.svc.plus:443'
                  '?encryption=none&type=xhttp&security=tls&host=jp-xconnect-02.svc.plus'
                  '&path=%2Fsplit&mode=auto&sni=jp-xconnect-02.svc.plus&fp=chrome'
                  '&alpn=h2%2Chttp%2F1.1%2Ch3#jp-xconnect-02.svc.plus',
        },
      ];
      return http.Response(jsonEncode(nodes), 200);
    });

    final first = await sync.syncNow(manual: true);
    expect(first.success, isTrue);
    expect(VpnConfig.nodes.map((n) => n.managedNodeId),
        ['jp-xconnect-01.svc.plus', 'jp-xconnect-02.svc.plus']);

    includeHk = true;
    final second = await sync.syncNow(manual: true);
    expect(second.success, isTrue);
    expect(VpnConfig.nodes.map((n) => n.managedNodeId), [
      'jp-xconnect-01.svc.plus',
      'jp-xconnect-02.svc.plus',
      'hk-xconnect-01.svc.plus',
    ]);
  });
}
