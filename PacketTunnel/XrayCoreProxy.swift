import Foundation

/// Integration point for an xray-core / libxray iOS framework.
///
/// To enable real acceleration:
/// 1. Add `libxray.xcframework` (built from xray-core mobile bindings) to the
///    PacketTunnel target.
/// 2. Implement the three methods below using the framework's API. A typical
///    flow is: write a JSON config to the App Group container, call
///    `startV2ray(configPath)`, then feed `ipPackets` into the tun2socks layer.
/// 3. In `CoreProxyFactory.make(configuration:)`, return `XrayCoreProxy`.
/// 4. Turn off demo mode in the app so the tunnel installs a default route.
final class XrayCoreProxy: CoreProxy {
    private let configuration: [String: Any]

    init(configuration: [String: Any]) {
        self.configuration = configuration
    }

    func start() {
        // TODO: call libxray start with a generated JSON config.
        print("[V2rayN] XrayCoreProxy.start() - framework not integrated yet.")
    }

    func stop() {
        // TODO: call libxray stop.
        print("[V2rayN] XrayCoreProxy.stop() - framework not integrated yet.")
    }

    func handle(ipPackets: [Data], protocols: [NSNumber]) {
        // TODO: forward packets to the tun2socks / lwip stack provided by libxray.
    }
}
