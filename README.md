# XConnect

<p align="center">
  <img src="assets/logo.png" alt="XConnect Logo" width="200"/>
</p>

## Open-source global AI connectivity | 开源全球 AI 连接

XConnect is an open-source, cross-platform connection client for everyday AI and developer tools. It brings connection controls, clear live status, and built-in network diagnostics together across **iOS, Android, macOS, Windows, and Linux**.

XConnect 是一款面向全球用户的开源 AI 连接加速工具，支持 **iOS、Android、macOS、Windows 和 Linux**。连接状态清晰可见；遇到波动时，可查看实时延迟、丢包和网络类型，并按建议检查“本设备 → 路由器 → 节点”链路。

<p align="center">
  <img src="docs/images/xconnect-platform-overview.png" alt="XConnect across iOS, Android, macOS, Windows, and Linux, with real-time diagnostics" width="100%"/>
</p>
<p align="center"><sub>Product overview · 产品界面示意；连接状态与网络指标为演示数据。</sub></p>

### What you can do | 主要功能

- **Connect across platforms｜跨平台连接** — Manage Xray/VLESS connection profiles and use the connection mode available on your device. VPN/tunnel behavior and system integration vary by platform.
- **See connection status｜状态实时可见** — Review connection state, latency, and traffic at a glance.
- **Diagnose network issues｜实时网络诊断** — Check latency, packet loss, network type, and each hop in the connection path. Diagnostics use TCP connection probes (not ICMP); results stay on your device.
- **Open source｜开放共建** — Explore the code, report issues, and contribute through GitHub.

### Start in three steps | 三步开始

**Register → Download → Sign in and connect**<br />
**注册 → 下载 → 登录并启动全球 AI 加速**

1. **Register｜注册** — Create an XConnect account from the [product page](https://xworktech.com/products/xconnect).
2. **Download｜下载** — Choose the client for your device from [GitHub Releases](https://github.com/ai-workspace-xstream/xconnect-app/releases).
3. **Sign in and connect｜登录并启动** — Sign in to the client, select a connection, and start. For manual setup, import a compatible VLESS profile.

> Core connection features work without signing in; Sync is optional and does not affect basic connectivity. Core 功能无需登录，Sync 为可选功能，不影响基本连接体验。

See the [XConnect product page](https://xworktech.com/products/xconnect) for the overview and [User Manual](docs/user-manual.md) for setup details. Platform-specific permissions and connection modes may differ.

## TL;DR

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d macos
make build-macos-arm64
```

## Downloads

<!-- SUPPORT_MATRIX:START -->
| 平台 | 架构 | 测试状态 | 下载 | 应用商店 |
|------|------|----------|------|----------|
| macOS   | arm64 | ✅ 已测试 | [DMG](https://github.com/ai-workspace-xstream/xconnect-app/releases/download/latest-49207506064-5e3de22/xconnect-release-v1.1.5-24.dmg) | [TestFlight 加入公测](https://testflight.apple.com/join/5gPuRsBr) |
| Linux   | x64   | ✅ 已测试 | [DEB](https://github.com/ai-workspace-xstream/xconnect-app/releases/download/latest-49207506064-5e3de22/xconnect-linux-amd64.deb) / [RPM](https://github.com/ai-workspace-xstream/xconnect-app/releases/download/latest-49207506064-5e3de22/xconnect-linux-x86_64.rpm) / [AppImage](https://github.com/ai-workspace-xstream/xconnect-app/releases/download/latest-49207506064-5e3de22/xconnect-linux.AppImage) / [TAR.GZ](https://github.com/ai-workspace-xstream/xconnect-app/releases/download/latest-49207506064-5e3de22/xconnect-linux-x64.tar.gz) / [ZIP](https://github.com/ai-workspace-xstream/xconnect-app/releases/download/latest-49207506064-5e3de22/xconnect-linux.zip) | Ubuntu PPA（预留） / OpenBuild（预留） |
| Windows | x64   | ✅ 已测试 | [Portable EXE](https://github.com/ai-workspace-xstream/xconnect-app/releases/download/latest-49207506064-5e3de22/xconnect-windows-portable.exe) / [ZIP](https://github.com/ai-workspace-xstream/xconnect-app/releases/download/latest-49207506064-5e3de22/xconnect-windows.zip) / [MSI](https://github.com/ai-workspace-xstream/xconnect-app/releases/download/latest-49207506064-5e3de22/xconnect-windows.msi) | [Microsoft Store](https://apps.microsoft.com/detail/9mx4zclgfk5h) |
| Android | arm64 | ✅ 已测试 | [APK](https://github.com/ai-workspace-xstream/xconnect-app/releases/download/latest-49207506064-5e3de22/app-release.apk) | [Google Play 加入公测](https://play.google.com/apps/testing/plus.svc.xconnect) |
| iOS | arm64     | ✅ 已测试 | [IPA](https://github.com/ai-workspace-xstream/xconnect-app/releases/download/latest-49207506064-5e3de22/xconnect.ipa) | [TestFlight 加入公测](https://testflight.apple.com/join/5gPuRsBr) |

> 自动更新：当前下载链接指向 GitHub Release [`latest-49207506064-5e3de22`](https://github.com/ai-workspace-xstream/xconnect-app/releases/tag/latest-49207506064-5e3de22).
<!-- SUPPORT_MATRIX:END -->

All download buttons currently point to the latest GitHub release page.

## Learn More

- [User Manual](docs/user-manual.md)
- [Developer Guide](docs/dev-guide.md)
- [Architecture Overview](docs/architecture_overview.md)
- [Packet Tunnel Design](docs/packet_tunnel_provider_design.md)
- [macOS Packet Tunnel Implementation](docs/macos-packet-tunnel-implementation.md)
- [iOS Design](docs/ios-design.md)
- [FFI Bridge Architecture](docs/ffi-bridge-architecture.md)
- [MCP Server Guide](docs/xconnect-mcp-server.md)
- [Apple IAP 1.2.0 上线规划](docs/app-store-workflow/2026-12-05-apple-iap-v1.2.0-plan.md)

## TODO（1.2.0 Apple IAP 上线待办）

详见 [docs/app-store-workflow/2026-12-05-apple-iap-v1.2.0-plan.md](docs/app-store-workflow/2026-12-05-apple-iap-v1.2.0-plan.md)：

- [x] **Phase 1（`1.1.4+18` 合规清理）**：移除桌面账单占位卡、启用应用内注销、可选工具默认关闭（`#362`）
- [ ] **M1（App Store Connect 与 Vault 前置）**：确认 Paid Applications Agreement / 税务 / 银行账户处于 `Active`；创建 Subscription Group 与 3 个自动续费 SKU（`PLUS-MONTHLY-2026` / `PRO-MONTHLY-V2` / `PRO-YEARLY-V2`）；配置 Server Notifications V2 URL 与 `.p8` 密钥进 Vault
- [ ] **M2（后端 `accounts` 先行上线）**：Schema 迁移 + `x5c` JWS 验签 + `/api/billing/apple/verify` 与 `/api/billing/apple/notifications` + Stripe 互斥与注销提醒
- [ ] **M3（客户端 1.2.0 接入）**：开启 Xcode `In-App Purchase` Capability；实现 Swift StoreKit 2 + Pigeon 桥接、`Transaction.updates` 监听、3.1.2 合规订阅页（`XCONNECT_APPLE_IAP_ENABLED` 区分 iOS/MAS 与直装 DMG）
- [ ] **M4（TestFlight Sandbox 验收与提审）**：跑通「购买 → 强杀补单 → 5 分钟自动续费 → 取消/到期 → 退款 → 恢复购买/防串号 → 注销提醒」，将 3 个新 IAP 商品随 1.2.0 一同提审
