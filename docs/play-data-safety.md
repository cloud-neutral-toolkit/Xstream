# XConnect · Google Play 数据安全复核

2026-12-13 · `plus.svc.xconnect` · 仅供复核，未提交。以所有在分发版本的行为并集填表，另核候选包。依据 [Google 填表规则](https://support.google.com/googleplay/android-developer/answer/10787469) 和 [ML Kit 披露说明](https://developers.google.com/ml-kit/android-data-disclosure)。

## 已验证

- Console → Latest releases and bundles。公开测试与 Closed Alpha 均全量分发 1.1.3 (17)，内部测试 1.1.1 (6)。生产 17 为草稿，内部另有空草稿。Alpha 草稿名 1.1.5 (22)，Latest version 为短横线，上传列表仅 17、15、6、1。没有证据绑定任一 22。
- App content → Actioned → Data safety 日期 10 月 29 日，摘要为不收集、不共享、数据未加密。Publishing overview 上次发布 12 月 11 日，未见待审或待发布声明。该摘要不能证明实际明文传输。[公开页](https://play.google.com/store/apps/details?id=plus.svc.xconnect) 同时宣称零日志、无收集和无共享。[隐私政策 §5a](https://xworktech.com/privacy) 已描述可选账号、授权和汇总流量。
- 本地 17.aab 清单为该包 1.1.3 (17)，SHA-256 为 `5ef43be4c9df3a86bcc5b32f7dd5ba2230781c889ddbb1568a8e1b81324f6b84`，含登录路径、ML Kit 初始化组件及条码库 17.3.0。未与 Play 原包逐字节匹配。6 未验包。
- 以下为 GitHub Release 资产摘要。通过 ZIP 分段读取核对两者清单均为 1.1.5 (22)、ML Kit 初始化组件、捆绑条码库 17.3.0。ARM64 libapp.so 的 CRC32 不同。未重新计算整包摘要。修复基线 335a626 与两标签之间仅文档差异。

|标签 / commit|app-release.aab SHA-256|ARM64 CRC32 十进制|
|---|---|---|
|v1.1.5-22 / 15bc40e|9e621885d0657c3c9b4796c877ee726df50fe61599dbc800a5716252000f2f04|1251093770|
|latest-48981335940-383c15d / 383c15d|b122c95fb81ee9195a5b5878d18328adc3a1f831cefde848ebe7e2208159a18c|3913830961|

## 两条路径与数据去向（源码推断）

取证位置相对 xconnect-app 335a626、Accounts 987cbde6、Playbooks 57db2150。17 的源码候选 22aa9ca 也有登录、授权和用量接口，不能据此确定 Play 构建来源。

|环节与证据|离机、接收方和用途|账号与留存|
|---|---|---|
|免登录 → 手动导入，lib/services/vpn_config_service.dart:361，lib/services/telemetry/telemetry_service.dart|配置保存到本机，未见此操作自动上传配置文件。连接会向所选节点提供连接凭据|本机保存至删除或清除。无需登录，节点凭据仍可能对应订阅账号|
|两路连接，android/app/src/main/kotlin/plus/svc/xconnect/{PacketTunnelController.kt:63,XConnectPacketTunnelService.kt:231}，vpn_config_service.dart:2079–2115|Android 本地 VPN 授权后建立接口。隧道向所选节点转发，解析器处理 DNS。路由可识别协议、目标主机；运营方说明不分析通信正文|转发设计为瞬时，未实测内存边界。节点可见来源和连接元数据，不能由此认定保存正文或浏览历史|
|两路运维，Playbooks roles/vhosts/xconnect_proxy/{templates/xray.proxy.template.json.j2:3,26,templates/xray-access.logrotate.j2:1,defaults/main.yml:44}、templates/xray.service.j2:15|自营代理访问日志用于运行监控、维护。模板启用协议识别及按用户计量|可能关联节点身份。默认每日或按 50M 轮转，保留 7 份，不代表固定天数。实际字段、覆盖、备份与删除未验|
|登录 → 授权，lib/services/session/session_manager.dart:187,233,310；Accounts api/api.go:1640,2174|邮箱或用户名、密码、按需 MFA、会话凭据发给默认 Accounts 或自选工作区，用于验证和防滥用。服务端可见 IP|关联用户。账号持久化，口令输入未证实留存。限流窗口 5 分钟，会话默认有效 24 小时，均非日志删除期限|
|授权 → 同步 → 查配额 → 连接，lib/services/sync/desktop_sync_service.dart:132,202,464，lib/services/account_usage_service.dart:54；Accounts api/network_access.go:247、api/accounting.go:94|带会话查询网络访问权限、节点、汇总与分桶，配置和配额为下行。未见独立硬件 ID 注册请求。Android VPN 权限与服务端授权分开|关联账号，节点有本机缓存。未证明存在单独设备绑定步骤|
|计量，Playbooks roles/vhosts/vector-agent/templates/vector.toml.j2:462，Accounts internal/store/accounting_postgres.go:114|启用时由节点经 Vector 发送汇总至计费服务，供配额计算，并非查询时上传历史|账号、节点、分钟桶、上下行字节可落库。期限未知，关闭用量卡不等于停止计量|
|两路的连通性检查，lib/screens/home_screen.dart:90,546，lib/services/tunnel_data_plane_probe.dart:150，lib/services/diagnostics/privacy_diagnostics.dart:24|检测可联系 Google、GitHub、OpenAI 等，目标可见出口 IP。主动出口诊断另联系 IPinfo，返回城市等|未见附账号，出口可能是代理地址。各接收方留存及用途未核|
|可选扫码，pubspec.yaml、lib/widgets/take_picture.dart:24|Google ML Kit 在本机识别。官方列出安装标识、设备与应用版本、耗时、错误、事件及输入尺寸等诊断分析数据|未见关联 XConnect 账号；Google 留存期限和首次发送时点未验。不能由依赖推断上传照片或二维码正文|

## Console 填写建议（逐项核对后使用）

总问题选 Yes。仅本机处理无需报。下表“否*”限第一方或受指示处理的服务商；核查托管、SDK、解析器、自选节点和探测站点的独立用途及用户主动传输例外。Google 表示 ML Kit 不继续向第三方传递，不足以单独证明开发者到 Google 的传输豁免。可选要求所有地区和版本均可避开该类采集。

|数据类型|收集 / 共享|必需性、瞬时性|用途及判据|
|---|---|---|---|
|Personal info → Email address|是 / 否*|可选，非瞬时|Account management、App functionality，邮箱登录。仅填入 email 字段的用户名不算邮箱|
|Personal info → User IDs|是 / 否*|登录可选，非瞬时；若所有连接强制关联身份则必需|Account management、App functionality、Fraud prevention, security and compliance，用户名、会话和权限、限流|
|Device or other IDs|是 / 待核 Google 角色|ML Kit 安装 ID，非瞬时。仅扫码触发才可选，启动即发送则必需|Analytics。若工作区另发设备标识，加 App functionality / 安全。核查 IP 是否用于标识设备|
|App info and performance → Diagnostics|是 / 同上|同扫码触发条件，非瞬时|Analytics，SDK 耗时、错误与环境。无崩溃报告证据不勾 Crash logs|
|App activity → App interactions|是 / 同上|同扫码触发条件，非瞬时|Analytics，SDK 功能使用事件。若还记录账号连接事件，补 App functionality 并重评必需性|
|App activity → Other actions|按可归到用户的服务使用量确认，若适用选是 / 否*|仅托管计量可避开时可选，落库非瞬时|App functionality，按账号计量。单纯下行配额不算上传，不据此勾 Purchase history|
|Location → Approximate location|待核 IPinfo 及网关 GeoIP 是否推断用户位置 / 待核|仅主动检查则可选，留存未知|App functionality，代理出口城市不必然是用户位置|
|Web browsing history、其他载荷类型|逐类核实可读性、日志字段与例外 / 待核节点及 DNS|仅内存实时处理且不超请求期才选瞬时；若所有用户必经则必需|App functionality。符合收集定义的瞬时处理仍须填表。仅隧道加密不足以证明端到端豁免，目标域名留存需复审|

传输加密总项暂不改成 Yes。核实所有版本、导入协议、DNS、SDK 和自选工作区，session_manager.dart:113 接受 HTTP 地址，需验证 Android 实际拦截。删除流程核对 lib/services/account_deletion_service.dart:76、应用内入口、网页入口及删除期限。§5a 建议保留正文转发与账号说明，补充以下运维、扫码和诊断范围，并在取得实际留存规则后同步 §8。

## 商店替换段落（中英文）

无需登录即可在本机导入配置。XConnect 使用 Android VpnService，通过加密隧道将流量转发到所选节点，不分析通信正文。路由可能使用目标域名。自营节点使用连接日志监控和维护服务。选择登录后，账号服务使用邮箱或用户名和授权信息验证访问权限、同步节点，并按账号提供汇总用量和配额。我们仅使用订阅数据提供网络加速服务，不向第三方提供订阅数据。DNS 查询由所选解析器处理，连通性检测会访问外部站点。Android 扫码使用 Google ML Kit，可能收集安装标识、使用事件和诊断信息。

Import a profile locally without signing in. XConnect uses Android VpnService to forward traffic through an encrypted tunnel to your selected server without analyzing message content. Routing may use destination names. We use connection logs on our servers for monitoring and maintenance. If you sign in, the account service uses your email or username and authorization information to verify access, sync nodes and provide account usage totals and quotas. We use subscription data only to provide network acceleration and do not share it with third parties. Your resolver handles DNS queries. Connectivity checks contact external sites. Google ML Kit for Android QR scanning may collect an installation ID, usage events and diagnostics.

## 验收边界

已通过 Flutter 手动导入、模拟权限与同步、配额、会话恢复和提示测试。未连接 Android 设备，未使用真实用户。待用专用测试账号及隔离节点复测 Play 17、内部 6 和最终选定的新包。核签名、安装来源及原始包摘要。分别记录冷启动、手动导入、扫码、登录、授权、同步、查配额、连接、断开时的接收方类别及字段名。用只读审计身份验证日志字段、轮转、下游和删除，禁止保存令牌、配置和原始用户日志。核对 §5a、实际 SDK 版本、处理协议和所有语言的商店副本后再决策。回退仅需撤销本提交。
