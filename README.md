# V2rayN iOS 演示工程

一个基于 **SwiftUI + Network Extension** 的 iOS 客户端骨架，实现了你要求的三个核心能力：

1. **设置订阅**：新增/删除订阅（名称 + http/https 链接），本地持久化。
2. **更新订阅**：拉取订阅内容，自动识别 base64 或明文，解析 VMess / VLESS / Trojan / Shadowsocks 节点。
3. **选择节点开启加速**：节点列表、搜索、延迟测试、单选，并通过 `NETunnelProviderManager` 启动/停止 Packet Tunnel。

> ⚠️ **重要说明（务必先读）**：`V2rayNDemo`（云端构建出的 IPA）是**可侧载演示版**，它的“连接成功”是 `VPNManager` 里 `DEMO_BUILD` 分支的**本地状态模拟**，不会调用 `NETunnelProviderManager.saveToPreferences`，因此：
> - 手机「设置 → 通用 → VPN 与设备管理」里**不会出现任何 VPN 配置**；
> - **不会有任何流量被代理/加速**。这是预期行为，不是 bug。
>
> 真正加速必须用完整版 target `V2rayN` + `PacketTunnel` 扩展，并且绕不开三样外部条件：付费 Apple Developer Program、Apple 批准的 Network Extension（Packet Tunnel Provider）权限、以及 `libxray.xcframework` + tun2socks。详见下方「真实加速落地清单」。  
> 只有 Windows 笔记本也能开发：见「只有 Windows 笔记本怎么办」，用云端 macOS 编译 + 免费 Apple ID 侧载 Demo 版先验证功能。

---

## 目录结构

```
.
├── project.yml                     # xcodegen 工程定义（App + Demo + PacketTunnel + Tests）
├── Package.swift                   # SwiftPM：纯逻辑单测（解析器 + xray 配置生成）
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
│   ├── PacketTunnelProvider.swift  # NEPacketTunnelProvider 入口、路由/DNS/包读取
│   ├── CoreProxy.swift             # 核心协议 + LibXrayRuntime 注册机制 + Mock + 工厂
│   ├── XrayConfigBuilder.swift     # 由节点配置生成完整 xray v5 JSON（四种协议）
│   └── XrayCoreProxy.swift         # 真实核心：生成 config、启停、转发 IP 包
├── Tests/V2rayNTests/              # Xcode 侧解析器单元测试
└── Tests/ParserTests/              # SwiftPM 单测（CI 实际执行）
```

---

## 只有 Windows 笔记本怎么办

编译 iOS App 必须有 macOS + Xcode，但这台机器不需要装 macOS。工程已经准备好两条路线：

### 路线 A（零成本起步，推荐先跑通）

**Windows 写代码 → GitHub Actions 云端 macOS 编译 → 免费 Apple ID 侧载 Demo 版**

1. 把本目录推到 GitHub 仓库（公开仓库的 macOS runner 免费且不限分钟；私有仓库按 GitHub Actions 额度计费，免费账户约每月 193 分钟 macOS 运行时间，单次构建通常几分钟）。
2. push 后自动触发 `.github/workflows/ios-build.yml`，它会：
   - 用 `xcodegen` 生成工程；
   - 编译校验 `V2rayNDemo`，并非阻塞地校验完整版 `V2rayN` + `PacketTunnel`；
   - 用 SwiftPM 跑订阅解析与 xray 配置生成单元测试；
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

## 真实加速落地清单

### 代码侧已经就绪（本仓库已完成，可直接用）

| 环节 | 实现 |
|---|---|
| 节点配置传给扩展 | `VPNManager` 写 `NETunnelProviderProtocol.providerConfiguration` 并调用 `startVPNTunnel(options:)`；扩展同时从 `protocolConfiguration` 与 `options` 合并读取 |
| 由节点生成 xray 配置 | `XrayConfigBuilder`：完整 xray v5 JSON，含 socks inbound、四种协议 outbound、streamSettings（tls/ws/grpc/h2/sni/host/path）、routing 规则；写入 App Group 容器 |
| 隧道路由与 DNS | `PacketTunnelProvider`：`fullTunnel` 时安装 `NEIPv4Route.default()`、DNS、MTU 1400，并从 `packetFlow` 持续读包 |
| 代理核心接线 | `XrayCoreProxy`：生成并持久化 config、启停 `LibXrayRuntime`、把每个 IP 包交给 tun2socks |
| 自动切换 | `CoreProxyFactory` 检测到已注册的 `LibXrayRuntime` 就自动用 `XrayCoreProxy`，否则回退到 `MockCoreProxy`（不会断网） |
| 单元测试覆盖 | `Tests/ParserTests` 在 CI 用 SwiftPM 验证四种协议解析 + xray JSON 生成 |

### 还缺的三样（代码之外，无法由这台 Windows 笔记本或免费 Apple ID 提供）

1. **付费 Apple Developer Program（$99/年）** + 向 Apple 申请 `com.apple.developer.networking.networkextension` 的 Packet Tunnel Provider 权限。免费个人团队签名时该 entitlement 会直接失效，扩展无法加载。
2. **macOS + Xcode 签名环境**（云端 Mac 租赁或借一台 Mac），且必须**真机**运行（Network Extension 不支持模拟器）。
3. **`libxray.xcframework` + tun2socks 组件**（xray-core mobile bindings，或自带 tun2socks 的封装）。

### 拿到以上条件后的操作步骤

1. 把 `libxray.xcframework`（及 tun2socks 依赖）拖进 `PacketTunnel` target 的 **Frameworks, Libraries, and Embedded Content**。
2. 新建一个实现 `LibXrayRuntime` 的类（在 `PacketTunnel/` 下），三个方法对应你的框架 API：
   - `start(configPath:socksPort:)`：用生成的 JSON 启动 xray，并启动 tun2socks 连到 `127.0.0.1:1080`；
   - `stop()`：停止核心与 tun2socks；
   - `feed(ipPacket:)`：把 `packetFlow` 读到的 IP 包喂给 tun2socks。
3. 在扩展启动处注册一次：`LibXrayRuntimeRegistry.register(YourRuntime())`。**不需要改工厂**，它会自动切到 `XrayCoreProxy`。
4. Xcode 里给 `V2rayN` 与 `PacketTunnel` 配好 Team、Packet Tunnel Provider 与 App Groups（`group.com.v2rayn.ios`），选择 `V2rayN` scheme 真机运行。
5. 首次连接会弹**系统 VPN 授权框**，同意后配置才会出现在「设置 → 通用 → VPN 与设备管理」。
6. 在 App「设置」页**关闭“演示模式”**，此时隧道才安装默认路由并接管 DNS，流量才会真正走代理。

节点配置字段见 `ProxyNode.providerConfiguration`：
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
| 隧道路由/DNS/包读取、节点配置传给扩展 | ✅（完整版） |
| 生成完整 xray v5 JSON 配置（四种协议） | ✅ 并有单测覆盖 |
| 代理核心接线（可注册 LibXrayRuntime） | ✅ 代码就绪 |
| Demo 版连接状态模拟、免费 Apple ID 侧载 | ✅ |
| 真实 VMess/VLESS/Trojan/SS 流量转发 | ❌ 需 libxray + tun2socks 二进制 |
| Network Extension 权限 / 应用商店分发 | ❌ 需付费账号 + Apple 审批 |

---

## 合规提示

请遵守所在地法律法规，仅将本工程用于合法合规的网络调试与学习场景。作者不对任何违规使用承担责任。
