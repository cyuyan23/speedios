# V2rayN iOS 演示工程

一个基于 **SwiftUI + Network Extension** 的 iOS 客户端骨架，实现了你要求的三个核心能力：

1. **设置订阅**：新增/删除订阅（名称 + http/https 链接），本地持久化。
2. **更新订阅**：拉取订阅内容，自动识别 base64 或明文，解析 VMess / VLESS / Trojan / Shadowsocks 节点。
3. **选择节点开启加速**：节点列表、搜索、延迟测试、单选，并通过 `NETunnelProviderManager` 启动/停止 Packet Tunnel。

> ⚠️ **重要说明**：本仓库提供的是完整 App 骨架 + 隧道协议接线 + 安全的演示核心（`MockCoreProxy`）。  
> iOS 上真正转发 VMess/VLESS/Trojan/SS 流量需要把 **xray-core / libxray 的 iOS framework** 接进 `PacketTunnel/XrayCoreProxy.swift`，并向 Apple 申请 Network Extension 权限。演示核心不会转发流量；默认开启的“演示模式”也不会接管系统默认路由，避免设备断网。  
> 只有 Windows 笔记本也能开发：见下方「只有 Windows 笔记本怎么办」，用云端 macOS 编译 + 免费 Apple ID 侧载 Demo 版先验证功能。

---

## 目录结构

```
.
├── project.yml                     # xcodegen 工程定义（App + Demo + PacketTunnel + Tests）
├── .github/workflows/ios-build.yml # 云端 macOS 编译 + 测试 + 产出未签名 IPA
├── Shared/
│   ├── Constants.swift             # Bundle ID / App Group / 隧道地址等常量
│   └── ConnectionStatus.swift      # 与 NetworkExtension 解耦的连接状态
├── V2rayN/
│   ├── App/V2rayNApp.swift         # @main
│   ├── Models/
│   │   ├── ProxyNode.swift         # 节点模型 + 传给隧道的 providerConfiguration
│   │   └── Subscription.swift      # 订阅模型
│   ├── Services/
│   │   ├── SubscriptionParser.swift# 订阅解析（base64、vmess/vless/trojan/ss）
│   │   ├── SubscriptionService.swift# 网络拉取
│   │   ├── AppStore.swift          # 状态、持久化、业务动作
│   │   ├── VPNManager.swift        # NetworkExtension 连接控制
│   │   └── LatencyTester.swift     # TCP 握手延迟测量
│   └── Views/                      # 订阅、节点、设置页面
├── PacketTunnel/
│   ├── PacketTunnelProvider.swift  # NEPacketTunnelProvider 入口
│   ├── CoreProxy.swift             # 核心代理协议 + Mock 实现 + 工厂
│   └── XrayCoreProxy.swift         # 真实核心接入点（TODO）
└── Tests/V2rayNTests/              # 解析器单元测试
```

---

## 只有 Windows 笔记本怎么办

编译 iOS App 必须有 macOS + Xcode，但这台机器不需要装 macOS。工程已经准备好两条路线：

### 路线 A（零成本起步，推荐先跑通）

**Windows 写代码 → GitHub Actions 云端 macOS 编译 → 免费 Apple ID 侧载 Demo 版**

1. 把本目录推到 GitHub 仓库（公开仓库的 macOS runner 免费且不限分钟；私有仓库按 GitHub Actions 额度计费，免费账户约每月 193 分钟 macOS 运行时间，单次构建通常几分钟）。
2. push 后自动触发 `.github/workflows/ios-build.yml`，它会：
   - 用 `xcodegen` 生成工程；
   - 编译完整 App 做校验、跑订阅解析单元测试；
   - 归档 **V2rayNDemo**（不含 Packet Tunnel、不含任何受限 entitlement）；
   - 产出未签名 `V2rayNDemo-unsigned.ipa` 作为 Artifact。
3. Windows 安装 **AltServer**（AltStore 桌面端）或 **Sideloadly**，登录你的**免费 Apple ID**，用数据线把 IPA 重新签名并安装到 iPhone。
4. 手机上在「设置 → 通用 → VPN 与设备管理」信任开发者。

能做到：订阅设置/更新、节点解析、搜索、测速、选择、连接按钮的**完整 UI 与状态流转**（Demo 版连接状态是本地模拟）。  
做不到：真实流量转发。免费个人团队拿不到 Network Extension 权限，Demo 版也刻意不包含 Packet Tunnel，避免签名/安装失败。

> 免费 Apple ID 侧载限制：最多同时装 3 个 App（含 AltStore 自身），签名 7 天过期，需要定期用电脑刷新；不要用于生产环境。

### 路线 B（要真实加速，迟早要有 Mac + 账号）

**云端 Mac 租赁（MacinCloud / MacStadium / AWS EC2 Mac 按小时计费）或借一台 Mac**

- 付费 Apple Developer Program（$99/年），并且 Network Extension（packet tunnel）权限通常需要向 Apple 申请，分发审核不保证通过。
- 在云端 Mac 上打开 `V2rayN.xcodeproj`，给 `V2rayN` 与 `PacketTunnel` 配置 Team 和：
  - **Network Extensions → Packet Tunnel Provider**
  - **App Groups**（默认 `group.com.v2rayn.ios`）
- 接入 `libxray.xcframework` 后选择真实 iPhone 运行（Network Extension **不支持模拟器**）。

### 如果你本地有 Mac

```bash
brew install xcodegen
cd /path/to/v2ray
xcodegen generate
open V2rayN.xcodeproj
```

在 Xcode 中选择对应 scheme 运行：
- `V2rayN`：完整版，需要付费账号 + Network Extension 权限；
- `V2rayNDemo`：可侧载演示版，免费账号即可；
- `V2rayNTests`：解析器单元测试。

---

## 接入真实代理核心

1. 获取/编译 `libxray.xcframework`（来自 xray-core 的 mobile bindings）。
2. 把 framework 添加到 `PacketTunnel` target 的 **Frameworks, Libraries, and Embedded Content**。
3. 在 `PacketTunnel/XrayCoreProxy.swift` 中实现：
   - `start()`：根据 `configuration` 生成 JSON 配置并启动核心；
   - `stop()`：停止核心；
   - `handle(ipPackets:protocols:)`：把 tun 数据包交给 tun2socks/lwip 栈。
4. 在 `CoreProxyFactory.make(configuration:)` 中返回 `XrayCoreProxy(configuration:)`。
5. 在 App“设置”页关闭“演示模式”，此时隧道会安装默认路由 (`0.0.0.0/0`) 并接管 DNS。

节点配置通过 `NETunnelProviderProtocol.providerConfiguration` 传递，字段见 `ProxyNode.providerConfiguration`：
`address`、`port`、`protocol`、`uuid`、`password`、`cipher`、`alterId`、`network`、`tls`、`sni`、`host`、`path`、`flow`、`fullTunnel`。

---

## 订阅格式示例

订阅正文可以是明文链接，也可以是这些链接拼接后的 base64：

```
vmess://<base64-json>
vless://UUID@host:port?encryption=none&security=tls&type=ws&path=%2Fws#名称
trojan://password@host:port?security=tls&sni=example.com#名称
ss://base64(method:password)@host:port#名称
```

解析逻辑见 `SubscriptionParserTests.swift`，包含可直接运行的示例。

---

## 已实现 vs 待实现

| 能力 | 状态 |
|---|---|
| 新增/删除订阅、本地持久化 | ✅ |
| 拉取并更新订阅、解析四种协议 | ✅ |
| 节点列表、搜索、单选、复制分享链接 | ✅ |
| TCP 延迟测试 | ✅ |
| 启动/停止 Packet Tunnel、状态同步 | ✅（完整版） |
| Demo 版连接状态模拟、免费 Apple ID 侧载 | ✅ |
| 真实 VMess/VLESS/Trojan/SS 流量转发 | ❌ 需接入 libxray |
| 应用商店分发权限 | ❌ 需向 Apple 申请 |

---

## 合规提示

请遵守所在地法律法规，仅将本工程用于合法合规的网络调试与学习场景。作者不对任何违规使用承担责任。
