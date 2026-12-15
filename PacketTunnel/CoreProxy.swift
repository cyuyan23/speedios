import Foundation

/// Abstraction between the Network Extension tunnel and a proxy core.
/// Replace `MockCoreProxy` with an xray/libxray-backed implementation to enable
/// real VMess/VLESS/Trojan/Shadowsocks acceleration.
protocol CoreProxy: AnyObject {
    func start()
    func stop()
    func handle(ipPackets: [Data], protocols: [NSNumber])
}

/// Safe placeholder used by the demo build: it starts the tunnel but does not
/// forward traffic. Keep demo mode enabled so the default route is untouched.
final class MockCoreProxy: CoreProxy {
    func start() {
        print("[V2rayN] MockCoreProxy started - no packets are forwarded.")
    }

    func stop() {
        print("[V2rayN] MockCoreProxy stopped.")
    }

    func handle(ipPackets: [Data], protocols: [NSNumber]) {
        // Intentionally discard packets. A real core would parse and proxy them.
    }
}

enum CoreProxyFactory {
    static func make(configuration: [String: Any]) -> CoreProxy {
        // Example for a real integration:
        // return XrayCoreProxy(configuration: configuration)
        MockCoreProxy()
    }
}
