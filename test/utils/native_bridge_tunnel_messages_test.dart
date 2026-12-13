import 'package:flutter_test/flutter_test.dart';
import 'package:xconnect/utils/native_bridge.dart';

void main() {
  group('NativeBridge.isTunnelStartAcceptedMessage', () {
    test('accepts Android pending and submitted messages', () {
      expect(
        NativeBridge.isTunnelStartAcceptedMessage('vpn_permission_requested'),
        isTrue,
      );
      expect(
        NativeBridge.isTunnelStartAcceptedMessage('start_submitted'),
        isTrue,
      );
    });

    test('rejects explicit failures', () {
      expect(
        NativeBridge.isTunnelStartAcceptedMessage(
          '启动失败: vpn_permission_denied',
        ),
        isFalse,
      );
      expect(
        NativeBridge.isTunnelStartAcceptedMessage('xray_start_failed'),
        isFalse,
      );
    });
  });

  test('pending Android consent is distinct from confirmed disconnect', () {
    final status = PacketTunnelStatus.fromMap({
      'status': 'disconnected',
      'lastError': 'vpn_permission_required',
      'permissionPending': true,
    });

    expect(status.status, 'connecting');
    expect(status.isStopped, isFalse);
    expect(
      NativeBridge.packetTunnelOccupiesVpnSlot(
        status: status.status,
        lastError: status.lastError,
      ),
      isFalse,
    );
  });

  group('NativeBridge.packetTunnelOccupiesVpnSlot', () {
    test('a connected tunnel owns the slot', () {
      expect(
        NativeBridge.packetTunnelOccupiesVpnSlot(status: 'connected'),
        isTrue,
      );
    });

    test('a tunnel genuinely coming up owns the slot', () {
      expect(
        NativeBridge.packetTunnelOccupiesVpnSlot(status: 'connecting'),
        isTrue,
      );
    });

    test('a start still awaiting VPN consent owns nothing', () {
      // Pixel 7a, 2026-09-20: the system consent dialog never delivered a
      // result, so the state stayed 'connecting' and proxy mode was blocked
      // behind "Packet Tunnel 已在运行" with no tunnel in sight.
      expect(
        NativeBridge.packetTunnelOccupiesVpnSlot(
          status: 'connecting',
          lastError: 'vpn_permission_required',
        ),
        isFalse,
      );
    });

    test('a tunnel releasing its resources still owns the slot', () {
      expect(
        NativeBridge.packetTunnelOccupiesVpnSlot(status: 'disconnecting'),
        isTrue,
      );
    });

    test('no idle or failed state ever blocks proxy mode', () {
      for (final status in [
        'disconnected',
        'invalid',
        'not_configured',
        'unsupported',
        'unknown',
      ]) {
        expect(
          NativeBridge.packetTunnelOccupiesVpnSlot(status: status),
          isFalse,
          reason: '"$status" must not block the proxy',
        );
      }
    });
  });

  group('NativeBridge.looksLikeDarwinPluginRegistrationError', () {
    test('detects NEVPNConnectionErrorDomain registration and plugin codes',
        () {
      for (final code in [12, 13, 14, 16]) {
        expect(
          NativeBridge.looksLikeDarwinPluginRegistrationError(
            'domain=NEVPNConnectionErrorDomain, code=$code, message=VPN会话失败',
          ),
          isTrue,
          reason: 'NEVPNConnectionErrorDomain code=$code should trigger repair',
        );
      }
    });

    test('detects NEVPNErrorDomain configuration/plugin codes', () {
      for (final code in [1, 4, 6]) {
        expect(
          NativeBridge.looksLikeDarwinPluginRegistrationError(
            'domain=NEVPNErrorDomain, code=$code, message=configuration stale',
          ),
          isTrue,
          reason: 'NEVPNErrorDomain code=$code should trigger repair',
        );
      }
    });

    test('detects signature and extension update messages', () {
      expect(
        NativeBridge.looksLikeDarwinPluginRegistrationError(
          'Signature check failed: 代码未能满足指定的代码要求',
        ),
        isTrue,
      );
      expect(
        NativeBridge.looksLikeDarwinPluginRegistrationError(
          'Validation of the extension failed',
        ),
        isTrue,
      );
      expect(
        NativeBridge.looksLikeDarwinPluginRegistrationError(
          'The VPN app used by the VPN configuration needed to be updated',
        ),
        isTrue,
      );
      expect(
        NativeBridge.looksLikeDarwinPluginRegistrationError(
          'The VPN app used by the VPN configuration is not installed',
        ),
        isTrue,
      );
    });

    test(
        'ignores permission denied and non-registration codes with exact boundaries',
        () {
      expect(
        NativeBridge.looksLikeDarwinPluginRegistrationError(
          'domain=NEVPNErrorDomain, code=5, message=permission denied',
        ),
        isFalse,
      );
      expect(
        NativeBridge.looksLikeDarwinPluginRegistrationError(
          'domain=NEVPNErrorDomain, code=10, message=other error',
        ),
        isFalse,
      );
      expect(
        NativeBridge.looksLikeDarwinPluginRegistrationError(
          'domain=NEVPNConnectionErrorDomain, code=6, message=serverNotResponding',
        ),
        isFalse,
      );
      expect(
        NativeBridge.looksLikeDarwinPluginRegistrationError(
          'domain=NEVPNConnectionErrorDomain, code=11, message=clientCertificateExpired',
        ),
        isFalse,
      );
    });
  });
}
